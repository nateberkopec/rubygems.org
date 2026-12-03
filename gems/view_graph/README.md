# ViewGraph

RubyGems.org loads this gem from `gems/view_graph` via Bundler. To build the same source as a standalone `.gem`, run these commands from the repository root:

```sh
mkdir -p tmp
cd gems/view_graph
gem build --strict view_graph.gemspec --output ../../tmp/view_graph-0.1.0.gem
```

Build from the gem directory so RubyGems resolves the packaged `lib/` files relative to the gem, not the Rails application. In another Rails app, install the artifact, add `gem "view_graph", "0.1.0"` to its Gemfile, and run `bundle install --local` if all dependencies are already installed.

Include `ViewGraph::Controller` once to get a memoized `page` method in controllers and views. No graph is allocated on requests that never use it.

```ruby
class ApplicationController < ActionController::Base
  include ViewGraph::Controller
end

class CatalogController < ApplicationController
  def index
    prepare_names
    page.fetch(:count, after: :names) { |names| names.size }
  end

  private

  def prepare_names
    page.fetch(:names) { Product.available.order(:name).pluck(:name) }
  end
end
```

Rails renders the usual template. Use `<%= page.count %>` or iterate over `page.names`. Each call to `fetch` defines a reader on this request's instance and submits work immediately. An `after:` dependency must already be registered; its reader need not have been called. Readers return the stored result or raise its error; they never launch or retry work. Register shared fields in ordinary controller methods or callbacks. Decide permissions on the calling thread before registering protected reads. Registering fields during guarded rendering is rejected in development and test.

To run the gem's tests from this directory with Rails, Minitest and `pg` installed, set `RAILS_ENV=test` and `DATABASE_URL` to a disposable PostgreSQL database, then run `ruby -Ilib test/request_graph_test.rb` with at least two connections.

You can also assemble a graph without a controller using `ViewGraph.new`. For existing class-based plans, the original declarations and explicit rendering helper remain available:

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
