# Where a view graph starts and stops

The controller starts a graph for the reads needed to construct a response. It does not move the whole request onto a worker. The same distinction applies to mounted engines, mail and Rack middleware. A route returning 200 does not tell us whether its reads are declared, or even whether we reached the expected page: the admin login screen also returns 200.

| Path | Keep on the caller | Declare before rendering |
| --- | --- | --- |
| HTML, JSON, Atom | Resolve the session, authorize, validate parameters and select the response format. | Fetch scoped display data. A conditional response may not need the representation at all. |
| Forms | Authorize submitted values, validate and save. Preserve the invalid record for redisplay. | Supply choices allowed for this user, in the request locale. Do not infer locale or user identity from a worker thread. |
| Avo and other admin engines | Authenticate at the mount and let the engine scope the record. Association frames are separate requests with their own gates. | Prepare the resolved records, form options and dashboard data. An unauthorized request may need a login graph, never the protected page graph. |
| Mail | Issue credentials, choose recipients according to application policy, and deliver on the existing path. | Declare reads used by the subject, body and recipient display. Rendering the body alone does not cover the whole message. |
| Static and binary responses | Validate or allowlist paths and preserve Rack's HTTP file-serving semantics. | When the app renders file contents, use a connection-free fetch. Do not replace streaming static-file delivery with an in-memory page field. |

For example, `Gemcutter::Middleware::Hostess` has two responsibilities in development. Its version lookup determines whether to increment download counters; it is part of a mutation, not a view read. Rack serves the binary file. Comparing this boundary with upstream `befbc0ccd` at `984c6fc42` gave identical status and body bytes, as well as matching `Content-Type`, `Content-Length`, `Content-Range`, `Last-Modified` and `Location`, for full GET, byte range, HEAD, conditional GET, download redirect, missing file and passthrough. The four requests to the known gem each performed one counter update on the caller thread, including HEAD and the 304. Do not move the accounting into a read-only graph or change it to count only 200s as part of a display migration.

## Verification

- The [stats proof and latency comparison](stats-view-graph.md) exercise eager database admission, field reads, dependency failures, late graph starts and SQL inside rendering. They do not detect arbitrary filesystem, cache or HTTP activity. Instrument the actual I/O boundary for those paths.
- [The standalone consumer](../script/prove_view_graph_consumer.rb) runs against the installed gem rather than the application path dependency. Its transaction and role/shard checks require PostgreSQL.
- Run `bin/rails test` and `bin/rails test:system` with the application dependencies. Inspect skipped cases separately. For Avo Advanced coverage, use the authorized Advanced bundle and license with `REQUIRE_AVO_PRO=true`; the open-source resource pages, middleware gates and direct policy checks do not exercise the licensed authorization client.
