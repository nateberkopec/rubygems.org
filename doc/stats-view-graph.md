# A fetch graph for RubyGems.org's `/stats` page

The view contract worked. Parallel fetching helped one request with a distant database, but made four simultaneous requests slower. The page uses the graph in both modes; background execution is opt-in.

## What runs

[`StatsController`](../app/controllers/stats_controller.rb) validates pagination, constructs one [`StatsPage`](../app/models/stats_page.rb), and renders the existing ERB with `stats:`. Construction starts the fetches; reading a field waits for its existing future. No template or helper gets a query builder, future, or Active Record relation.

```text
page number -> ranked (name, slug, downloads) rows -> MAX(count), only for nonempty rows
               indexed gem count
               active user count
               total downloads
```

The last three nodes have no dependencies. The leaderboard reads names and counts from the same join the original page used, without hydrating download records. Each frozen row exposes three fields. Pagination still uses RubyGems.org's fixed page cap. The maximum is the original model query, not the first row on the current page: version download rows can affect the scale. The controller declares that dependency before rendering; its continuation runs on completion, not on first access.

[`ViewFetches`](../app/models/view_fetches.rb) uses eager `concurrent-ruby` futures. Workers run inside the Rails executor, use the originating database role and shard, and disallow writes. A caller already holding a connection or in a transaction runs the graph inline. The opt-in executor has two background threads per process and a bounded queue; when full, the submitting thread runs the task. The default is inline execution.

The [development/test guard](../app/models/render_query_guard.rb) observes `sql.active_record` on the rendering fiber, including inside layout, helper and model calls. It reports the first lookup, even a query-cache hit. The stack trace retains the template call site. This is a diagnostic after the SQL event, not a pre-execution firewall. It doesn't police HTTP, direct PG calls, or work deliberately moved to another fiber. Worker SQL is not a violation, even when it overlaps ERB.

## Evidence

Base: [`befbc0ccd6`](https://github.com/rubygems/rubygems.org/commit/befbc0ccd6). Ruby 4.0.10, Rails 8.1.4.1, PostgreSQL 18.6, local arm64 Mac. A disposable database contained 25 ranked gems, including indexed and unindexed entries, a global download counter, and a version with a larger count than the top gem.

- The serialized `<main>` had the same SHA-256 as upstream in both graph modes on pages 1, 2, 3 and 10 (10, 10, 5 and 0 rows). This covers links, counts, meter widths, entry ranges and pagination, not just status codes.
- The [proof script](../script/prove_stats_graph.rb) held the user-count worker at a gate. ERB reached `stats.users` while the count was pending. The dependent maximum finished before ERB read it. Opening the gate let the response finish with HTTP 200. An empty leaderboard issued no maximum query.
- In the actual meter helper's row loop, an injected `owners` read raised `NoMethodError`; an injected `Rubygem.find_by!` raised `UndeclaredQuery` on the first row, with both cold and warm query caches. These injections exist only in the proof process.
- The existing stats controller and Chromium system tests passed (8 tests, 28 assertions). A signed-in smoke request also rendered its account menu.

### Request measurements

The [profiler](../script/profile_stats.rb) requests the full Rack endpoint in test mode, not just the model or SQL. Each cell is one run of 100 measured requests after warmup. The four-client run uses four request threads in one process, 25 sequential requests each. The delayed database is the same Postgres instance behind a Toxiproxy downstream latency toxic of 5 ms. Rails' connection pool size was five throughout.

| Database / clients | Upstream p50 / p95 | Inline graph p50 / p95 | Two-worker graph p50 / p95 |
| --- | ---: | ---: | ---: |
| Local / 1 | 5.10 / 18.75 ms | 5.16 / 20.13 ms | 4.49 / 18.05 ms |
| Added latency / 1 | 38.49 / 53.59 ms | 41.74 / 59.02 ms | 25.59 / 37.89 ms |
| Added latency / 4 | 38.68 / 80.45 ms | 37.02 / 84.76 ms | 65.82 / 94.64 ms |

Every measured single-client request issued five queries in all three modes. Upstream and inline never overlapped two SQL events; the worker graph did so on all 100 requests in each database condition. At four clients with added latency, throughput was **82.5 requests/s upstream, 80.1 inline, 57.1 async**. A shared two-worker queue can serialize work that independent request threads would otherwise run concurrently. The experiment measures the reversal; it doesn't isolate all the sources of queuing time.

The inline graph is the control for the narrower projection and other code changes. The tiny local timings are noisy. This is not a production dataset, a Puma load test, or a claim about RubyGems.org traffic. `/stats` has no fragment-cache miss planning or viewer-dependent row authorization. Cross-connection reads don't share a snapshot, and abandoned requests don't cancel already queued nodes. Before enabling workers on a busy endpoint, measure checkout and executor queue waits at its real concurrency. None of that is required to use the read contract.

## Reproduce

Use the normal app dependencies, a local cache, and a **new, empty test database**. Set `RAILS_ENV=test`, point `DATABASE_URL` at that database, load `db:schema:load`, and build the test assets (`env RAILS_GROUPS=assets bin/rails tailwindcss:build`). For the dataset above, run this SQL once in the new database:

```sql
WITH gems AS (
  INSERT INTO rubygems (name, indexed)
    SELECT 'view-graph-' || n, n % 3 <> 0 FROM generate_series(1, 25) AS n
    RETURNING id
)
INSERT INTO gem_downloads (rubygem_id, version_id, count)
  SELECT id, 0, id * 10 FROM gems;
INSERT INTO gem_downloads (rubygem_id, version_id, count)
  VALUES (0, 0, 3250), (1, 1, 400);
```

```fish
bin/rails runner --skip-executor script/profile_stats.rb
env STATS_GRAPH_ASYNC=1 bin/rails runner --skip-executor script/profile_stats.rb
env STATS_GRAPH_ASYNC=1 bin/rails runner --skip-executor script/prove_stats_graph.rb
env CLIENTS=4 SAMPLES=25 STATS_GRAPH_ASYNC=1 bin/rails runner --skip-executor script/profile_stats.rb
```

For the baseline, run `bin/rails runner --skip-executor /absolute/path/to/script/profile_stats.rb` in an unchanged checkout of the base revision, against the same database and assets. To repeat the delayed runs, put Toxiproxy in front of Postgres, set its downstream `latency` to `5` (no jitter), and change only the host/port in `DATABASE_URL`. Run the app's existing tests against a separate, unseeded test database.
