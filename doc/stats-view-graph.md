# How much latency can a Rails view graph hide?

This experiment gives one `/stats` request an otherwise idle database pool. It measures the full HTTP response, not just the duration of the slowest query. All four independent reads can be in PostgreSQL before ERB reads a single field. At 20 ms added database latency, the median fell from 132.45 ms upstream to 28.71 ms. The same four queries executed inline took 97.74 ms: scheduling alone accounted for a 3.4x speedup. With a local database the difference from upstream was only 0.61 ms. These are best-case request measurements, not throughput or fairness results.

## The API

The controller starts the graph and passes one read-only object to the template:

```ruby
page = StatsPage.start(page: page_number)
render_page page
```

A [`ViewGraph`](../gems/view_graph/lib/view_graph.rb) subclass declares its fields. These are the actual declarations for the three totals in [`StatsPage`](../app/models/stats_page.rb):

```ruby
fetch(:gems) { Rubygem.total_count }
fetch(:users) { User.count }
fetch(:downloads) { GemDownload.total_count }
```

The fourth field, `rankings`, takes `|page:|` from `start(page:)`. The template uses `page.gems` and `page.rankings.records`; those readers can wait or raise, but cannot schedule a query. Each row exposes only `name`, `slug` and `downloads`. An unknown field raises even if the corresponding Active Record association would have been cached. Explicit SQL from a helper, model or layout on the rendering fiber raises in development/test, including on a query-cache hit. This is a diagnostic, not a sandbox for arbitrary Ruby I/O.

For a genuine dependency, declare the parent field names first, then use `after:`. For example, this declaration joins two parent results without any view read:

```ruby
fetch(:totals, after: %i[gems users]) { |gems, users| [gems, users] }
```

Parent values are passed in declaration-list order. A single parent can be a symbol. The child becomes runnable when all its parents succeed, not when a template reaches it; a parent failure propagates to its readers/dependents. Conditions belong in this plan, not in ERB. The page retains handles to its declared work internally and exposes only named readers.

## One round of SQL

| Field | Work |
| --- | --- |
| `gems` | Count indexed gems |
| `users` | Count non-deleted users |
| `downloads` | Read the global counter |
| `rankings` | Fetch this page's names and counts, plus the global graph-meter maximum |

The old graph waited for the leaderboard to return before issuing a separate `MAX`. Its value doesn't depend on the rows; only the **need** for it does. The new leaderboard paginates in a subquery and selects the existing global maximum as an uncorrelated scalar in the outer query. PostgreSQL can calculate it once for a nonempty result, without another round trip. On the empty-page fixture, `EXPLAIN ANALYZE` reports zero executions of the maximum subplan. The scale is still global, not the largest download count on the current page.

[`ViewGraph::Fetches`](../gems/view_graph/lib/view_graph/fetches.rb) runs synchronous AR queries on one executor per AR pool. Giving each ready node a worker avoids nesting `load_async` inside a second scheduler. The pool's configured `max_connections` is the default worker limit. `VIEW_GRAPH_CONNECTIONS=X` can lower it but cannot exceed a finite pool limit. `1` runs the same plan inline. A caller already holding a connection or in a transaction also runs inline. Workers preserve role/shard, prevent writes, and return connections after each node. They don't reserve connections for unready nodes. The worker limit is shared across requests, not allocated per graph. Starting a plan with database fields can itself wait for checkout: the caller checks for an open transaction before scheduling. File-only and HTTP-only plans skip that checkout, but still share the bounded executor. A connection-free field therefore does not guarantee an immediately available worker.

## Single-client measurements

One Mac, Ruby 4.0.10, Rails 8.1.4.1, PostgreSQL 18.6, five available app connections. A dedicated test database held 25 ranked gems. For each cell: 10 warmup requests, then 100 sequential anonymous Rack requests. The direct column uses local PostgreSQL; the others add a 5 or 20 ms downstream Toxiproxy latency toxic in front of the same database. No SQL tracing or gates are installed for the timed requests. Each cell is **p50 / p95**, in milliseconds.

| Page / execution | Statements | Direct | +5 ms | +20 ms |
| --- | ---: | ---: | ---: | ---: |
| Upstream | 5 | 5.29 / 24.16 | 42.12 / 54.52 | 132.45 / 154.96 |
| Previous graph, two workers | 5 | 5.98 / 23.33 | 25.40 / 38.17 | 78.78 / 91.90 |
| New graph, inline | 4 | 6.15 / 23.01 | 34.28 / 54.42 | 97.74 / 112.92 |
| New graph, two workers | 4 | 5.03 / 22.32 | 18.19 / 32.07 | 50.29 / 65.13 |
| New graph, pool-width | 4 | 4.68 / 19.26 | 10.53 / 25.53 | 28.71 / 43.55 |

Use **new inline vs. new pool-width** to isolate scheduling: same SQL, object construction and HTML. Upstream vs. new includes both scheduling and the improved query shape. With enough available connections the SQL critical path falls from five sequential statements upstream to one round of four independent statements. For very short local queries, the SQL need not actually overlap; the ability to overlap matters when the database or network takes time. This is a warm best-case experiment, not a prediction for production, a cold pool, or concurrent traffic. The [earlier two-worker experiment](https://github.com/nateberkopec/rubygems.org/blob/aa25ef418/doc/stats-view-graph.md) measured a different workload under contention.

## Checks

To check the standalone gem, first [build and install it](../gems/view_graph/README.md). Outside the application bundle, with Rails and `pg` installed, run `ruby script/prove_view_graph_consumer.rb` with `RAILS_ENV=test` and `DATABASE_URL` pointing to a disposable PostgreSQL database. Use a pool with at least two connections and leave `VIEW_GRAPH_CONNECTIONS` unset. The script boots a separate Rails app, makes HTTP requests, and checks two roles and two shards using distinct pools against that database. A transaction-local PostgreSQL setting verifies that an inline fetch sees the caller's uncommitted state and preserves its lease. Both worker and inline fetches must reject writes.

- The `<main>` SHA-256 matches upstream on pages 1, 2, 3 and 10: a full first and second page, a partial page, and an empty page. It covers the rendered counts, links, meter widths and pagination.
- [`prove_stats_parallelism.rb`](../script/prove_stats_parallelism.rb) holds ERB before its first read, adds an advisory-lock gate to each real SQL statement, then inspects `pg_stat_activity` through a separate connection outside the AR pool. In pool-width mode it found `gems`, `users`, `downloads` and `rankings` on four distinct backends, with four of five AR connections busy and no checkout waiters. It also verified two connections with `X=2`, one inline, and two when `X=9` against a pool of two. Each request completed with all connections returned. These are statements admitted concurrently, not four CPUs observed executing simultaneously.
- [`prove_stats_graph.rb`](../script/prove_stats_graph.rb) checks the empty-page maximum, missing fields, hidden SQL (including cache hits), and starting a graph on row one. It verifies that rendering can reach a pending value, a two-parent continuation finishes before its field is read, and a failed lookup releases its connection without running its dependent or retrying. It also checks that a caller-thread policy decision gates connection-free I/O.
- The stats controller, stats Chromium system test and gem download model tests passed (28 tests, 65 assertions).

## Reproduce

Use the normal app dependencies, a local cache, and a **new, empty test database**. Set `RAILS_ENV=test`, point `DATABASE_URL` at that database, load `db:schema:load`, and build test assets (`env RAILS_GROUPS=assets bin/rails tailwindcss:build`). Seed the benchmark database once:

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
bin/rails runner --skip-executor script/prove_stats_graph.rb
bin/rails runner --skip-executor script/prove_stats_parallelism.rb
env VIEW_GRAPH_CONNECTIONS=1 bin/rails runner --skip-executor script/profile_stats.rb
env VIEW_GRAPH_CONNECTIONS=2 bin/rails runner --skip-executor script/profile_stats.rb
bin/rails runner --skip-executor script/profile_stats.rb
```

For comparisons, run this revision's profiler by absolute path from clean checkouts of `befbc0ccd6` (upstream) and `aa25ef418` (old graph, `STATS_GRAPH_ASYNC=1`) against the same database and assets. To add database latency, change only the port in `DATABASE_URL` to a Toxiproxy listener with the specified downstream delay and no jitter. Run the app's existing tests against a separate, unseeded test database.
