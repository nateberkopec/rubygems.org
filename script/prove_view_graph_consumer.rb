# frozen_string_literal: true

require "tmpdir"
require "view_graph"
require "action_controller/railtie"
require "active_record/railtie"
require "rack/mock"

abort "Run against a disposable PostgreSQL database in test" unless Rails.env.test? && ENV.fetch("DATABASE_URL", "").start_with?("postgres")

class Consumer < Rails::Application
  config.root = Dir.mktmpdir("view-graph-consumer")
  at_exit { FileUtils.remove_entry(config.root) }
  config.eager_load = false
  config.secret_key_base = "0" * 64
  config.hosts.clear
  config.consider_all_requests_local = true
  config.action_dispatch.show_exceptions = :none

  class CatalogPage < ViewGraph
    input :allowed? do |thread:|
      Thread.current.equal?(thread)
    end
    fetch :value, after: :allowed? do |allowed, thread:|
      raise "wrong execution context" unless allowed && Thread.current != thread
      ActiveRecord::Base.connection_pool.with_connection { |db| db.select_value("SELECT 17") }
    end
  end

  class CatalogController < ActionController::API
    include ViewGraph::Rendering

    def show
      page = CatalogPage.start(thread: Thread.current)
      render_page(page) { |data| render json: { value: data.value } }
    end

    def hidden
      render_page(ViewGraph.start) do
        ActiveRecord::Base.connection_pool.with_connection { |db| db.select_value("SELECT 18") }
        head :ok
      end
    end
  end
end

Consumer.initialize!
Consumer.routes.draw do
  get "/catalog" => "consumer/catalog#show"
  get "/hidden" => "consumer/catalog#hidden"
end
http = Rack::MockRequest.new(Consumer)
r = http.get("/catalog")
raise "#{r.status}: #{r.body}" unless r.status == 200 && JSON.parse(r.body) == { "value" => 17 }
begin
  http.get("/hidden")
  raise "hidden read escaped guard"
rescue ViewGraph::RenderGuard::UndeclaredQuery => e
  raise unless e.message.include?("SELECT 18")
end
spec = Gem.loaded_specs.fetch("view_graph")
raise unless $LOADED_FEATURES.grep(%r{/view_graph(?:/[^/]+)?\.rb\z}).all? do |path|
  path.start_with?("#{spec.full_gem_path}/")
end
puts "PASS independent Rails consumer: installed gem #{spec.version}, request-thread input, pooled PostgreSQL read, guarded response"

base = ActiveRecord::Base
config = base.connection_db_config.configuration_hash
base.connects_to shards: { default: { writing: config, reading: config }, replica_test: { writing: config, reading: config } }
kind = Class.new(ViewGraph) do
  fetch :context do
    db = ActiveRecord::Base.connection_pool
    db.with_connection do |c|
      [Thread.current, ActiveRecord::Base.current_role, ActiveRecord::Base.current_shard, db, c.select_value("SELECT pg_backend_pid()"),
       c.select_value("SELECT current_setting('view_graph.marker', true)")]
    end
  end
  fetch :write do
    ActiveRecord::Base.connection_pool.with_connection { |c| c.execute("CREATE TEMP TABLE view_graph_readonly_probe (i int) ON COMMIT DROP") }
  end
end
def verify_write_rejected(plan)
  plan.write
  raise "fetch allowed a database write"
rescue ActiveRecord::ReadOnlyError => e
  raise unless e.message.include?("CREATE TEMP TABLE")
end

caller_thread = Thread.current
%i[writing reading].product(%i[default replica_test]).each do |role, shard|
  base.connected_to(role:, shard:) do
    pool = base.connection_pool
    raise "caller already holds connection" if pool.active_connection?
    plan = kind.start
    worker, got_role, got_shard, got_pool, _, marker = plan.context
    unless worker != caller_thread && got_role == role && got_shard == shard && got_pool.equal?(pool) && marker.blank?
      raise "worker selected wrong role or shard"
    end
    verify_write_rejected(plan)
    raise "worker leaked a connection" unless pool.stat[:busy].zero?
  end
end
base.connected_to(role: :writing, shard: :replica_test) do
  pool = base.connection_pool
  pool.with_connection do |c|
    pid = c.select_value("SELECT pg_backend_pid()")
    c.transaction do
      c.execute("SELECT set_config('view_graph.marker', 'uncommitted', true)")
      plan = kind.start
      raise "lost transaction state" unless plan.context == [caller_thread, :writing, :replica_test, pool, pid, "uncommitted"]
      verify_write_rejected(plan)
      raise "worker released caller connection" unless pool.active_connection?.equal?(c)
      raise ActiveRecord::Rollback
    end
    raise "transaction marker survived rollback" if c.select_value("SELECT current_setting('view_graph.marker', true)").present?
  end
  raise "caller connection leaked" unless pool.stat[:busy].zero?
end
puts "PASS: role and shard preserved, pooled and inline writes rejected, transaction visibility and rollback preserved"
