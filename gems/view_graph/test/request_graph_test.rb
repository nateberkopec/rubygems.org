require "minitest/autorun"
require "tmpdir"
require "view_graph"
require "action_controller/railtie"
require "active_record/railtie"
require "rack/mock"

class RequestGraphTest < Minitest::Test
  class Application < Rails::Application
    config.root = Dir.mktmpdir("request-graph-test")
    at_exit { FileUtils.remove_entry(config.root) }
    config.eager_load = false
    config.secret_key_base = "0" * 64
    config.hosts.clear
    config.action_dispatch.show_exceptions = :none
  end

  class CatalogController < ActionController::Base
    include ViewGraph::Controller

    prepend_view_path File.expand_path("views", __dir__)
    before_action :prepare_label, only: :index

    def index
      page.fetch(:title, after: :label, &:upcase)
    end

    def empty
      head(page.respond_to?(:title) ? :conflict : :no_content)
    end

    private

    def prepare_label
      label = params.expect(:label)
      page.fetch(:label, connection: false) { label }
    end
  end

  Application.initialize!
  Application.routes.draw do
    get "/catalog" => "request_graph_test/catalog#index"
    get "/empty" => "request_graph_test/catalog#empty"
  end

  def test_implicit_template_shares_the_graph_with_callbacks_and_action_only_for_this_request
    client = Rack::MockRequest.new(Application)
    %w[first second].each do |label|
      response = client.get("/catalog?label=#{label}")

      assert_equal 200, response.status
      assert_equal "#{label}:#{label.upcase}", response.body.strip
    end
    assert_equal 204, client.get("/empty").status
  end

  def test_registration_starts_work_and_dependencies_without_readers
    started = Concurrent::Event.new
    release = Concurrent::Event.new
    ready = Concurrent::Event.new
    graph = ViewGraph.new
    graph.fetch(:first, connection: false) do
      started.set
      raise "first was never released" unless release.wait(5)
      11
    end

    assert started.wait(5), "first must start before registration of the next field"
    graph.fetch(:second) { ActiveRecord::Base.connection_pool.with_connection { |db| db.select_value("SELECT 7") } }
    graph.fetch(:answer, after: %i[second first]) { |second, first| ready.set
 [second, first] }

    refute_predicate ready, :set?
    release.set

    assert ready.wait(5), "dependent must not require a field read"
    assert_equal [7, 11], graph.answer
    assert_same graph.answer, graph.answer
  ensure
    release.set
  end

  def test_later_registration_inside_a_transaction_uses_the_callers_lease
    graph = ViewGraph.new
    graph.fetch(:worker) { Thread.current }

    refute_same Thread.current, graph.worker
    ActiveRecord::Base.transaction do
      graph.fetch(:inline) { [Thread.current, ActiveRecord::Base.current_transaction.open?] }

      assert_equal [Thread.current, true], graph.inline
    end
  end

  def test_invalid_registration_does_not_run_work
    graph = ViewGraph.new
    graph.fetch(:value, connection: false) { 1 }
    assert_raises(ArgumentError) { graph.fetch(:value) { flunk } }
    assert_raises(ArgumentError) { graph.fetch(:value!) }
    assert_raises(KeyError) { graph.fetch(:other, after: :unknown) { flunk } }
    assert_raises(ViewGraph::RenderGuard::LateStart) do
      ViewGraph::RenderGuard.check("catalog/index") { graph.fetch(:late) { flunk } }
    end
    refute_respond_to graph, :other
    refute_respond_to graph, :late
    assert_equal 1, graph.value
  end

  def test_failure_is_not_retried_and_prevents_the_dependent_from_running
    graph = ViewGraph.new
    attempts = Concurrent::AtomicFixnum.new
    graph.fetch(:bad) { attempts.increment
 raise ArgumentError, "failed lookup" }

    graph.fetch(:dependent, after: :bad) { flunk }
    %i[dependent bad bad].each do |field|
      error = assert_raises(ArgumentError) { graph.public_send(field) }
      assert_equal "failed lookup", error.message
    end
    assert_equal 1, attempts.value
  end
end
