# ViewGraph

RubyGems.org loads this gem from `gems/view_graph` via Bundler. To build the same source as a standalone `.gem`, run these commands from the repository root:

```sh
mkdir -p tmp
cd gems/view_graph
gem build --strict view_graph.gemspec --output ../../tmp/view_graph-0.1.0.gem
```

Build from the gem directory so RubyGems resolves the packaged `lib/` files relative to the gem, not the Rails application. In another Rails app, install the artifact, add `gem "view_graph", "0.1.0"` to its Gemfile, and run `bundle install --local` if all dependencies are already installed.

Start a read plan in the controller, then pass it to a Rails template as the `page` local:

```ruby
class CatalogPage < ViewGraph
  input :title
  fetch(:names) { |scope:, **| scope.order(:name).pluck(:name).freeze }
  fetch(:count, after: :names) { |names, **| names.size }
end

class CatalogController < ApplicationController
  include ViewGraph::Rendering

  def index
    render_page CatalogPage.start(title: "Catalog", scope: Product.available)
  end
end
```

`start` schedules every declared fetch. Independent fields can run together. A dependent block receives its parents' results in declaration order, then the original keyword inputs. Only names declared with `input` or `fetch` become page readers. Reading `page.names` waits for the existing result; it does not launch work. Fetch blocks should return materialized display data, not lazy relations. Freezing the page does not freeze objects returned by loaders.

`render_page` guards rendering in development and test against Active Record queries, including query-cache hits. Pass `template:` to select a template or `view:` for a renderable class initialized with `page:`. For a static template, call `render_page` without an argument. It passes an empty page and applies the same guard without setting up a database executor. Starting another graph inside guarded rendering raises `ViewGraph::RenderGuard::LateStart` before its inputs run or workers start. The guard does not intercept arbitrary non-Active Record I/O.

Including `ViewGraph::Rendering` also guards Rails' `render_to_body` boundary for implicit templates and ordinary `render` calls. This catches SQL inside serializers and layouts even on error responses. Arguments evaluated before `render` are outside that boundary. Use the block form to guard response construction as well.

An `input` with a block is calculated once on the calling thread, before any fetch starts. Use it for request-bound policy decisions: `input(:allowed?) { |policy:, **| policy.show? }`. A fetch can depend on an input just like a fetch result: `fetch(:details, after: :allowed?) { |allowed, record:, **| record.details.to_a if allowed }`. Both blocks receive the original start keywords; a declared dependency passes its value positionally.

For responses without a template, `render_page(plan) { |page| render json: page.rows }` guards the block, including evaluation of the renderer arguments and serialization. Rails still selects the response format and status.

Each pool has one shared executor. Its maximum width is the pool limit, optionally lowered by `VIEW_GRAPH_CONNECTIONS`. Set an explicit positive width for unlimited pools. One worker, an already-held connection, or an open transaction runs the plan inline. Workers use the originating role and shard with writes disabled. Declare a file or HTTP read with `fetch(:body, connection: false) { ... }` to use the same bounded scheduler without reserving an Active Record connection while waiting on I/O. Pass request-specific inputs explicitly rather than relying on thread-local controller state.
