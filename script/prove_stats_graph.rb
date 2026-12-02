# frozen_string_literal: true

require "rack/mock"

abort "Run in test with at least two connections" unless Rails.env.test? &&
  [ENV["VIEW_GRAPH_CONNECTIONS"]&.to_i, ActiveRecord::Base.connection_pool.max_connections].compact.min.to_i >= 2

get = lambda do |path|
  response = Rack::MockRequest.new(Rails.application).get(path, "HTTP_HOST" => "localhost")
  raise "#{path}: HTTP #{response.status}" unless response.status == 200
  response.body
end

first_name = Rubygem.by_downloads.pick(:name)
abort "Seed 1-90 ranked gems in a disposable database first" unless first_name && Rubygem.by_downloads.count <= 90

sql = Queue.new
record = ->(event) { sql << event.payload[:sql] }
empty = ActiveSupport::Notifications.subscribed(record, "sql.active_record") { get.call("/stats?page=10") }
raise "Expected an empty page" if empty.include?('data-testid="stats-graph-gem-meter"')
statements = Array.new(sql.size) { sql.pop }
ranking_query = statements.find { |statement| statement.include?("(#{GemDownload::MAXIMUM_COUNT_SQL})") }
raise "Expected a single leaderboard query" unless ranking_query && statements.exclude?(GemDownload::MAXIMUM_COUNT_SQL)
plan = ActiveRecord::Base.connection_pool.with_connection { |c| c.select_value("EXPLAIN (ANALYZE, FORMAT JSON) #{ranking_query}") }
subplans = JSON.parse(plan).first.fetch("Plan").fetch("Plans")
maximum = subplans.find { |step| step["Parent Relationship"] == "InitPlan" }
raise "Missing maximum subplan" unless maximum
raise "Computed maximum on an empty page" unless maximum.fetch("Actual Loops").zero?
puts "PASS: PostgreSQL skipped the maximum on the empty page"

probe = nil
reads = 0
StatsPage::GemRow.prepend(Module.new do
  define_method(:downloads) do
    reads += 1
    case probe
    when :owners then public_send(probe)
    when :query, :cached then Rubygem.find_by!(name:)
    end
    super()
  end
end)
ViewGraph::RenderGuard.singleton_class.prepend(Module.new do
  define_method(:check) do |template, &render|
    Rubygem.find_by!(name: first_name) if probe == :cached
    super(template, &render)
  end
end)

{ owners: [NoMethodError, "owners"], query: [ViewGraph::RenderGuard::UndeclaredQuery, "Rubygem Load"],
  cached: [ViewGraph::RenderGuard::UndeclaredQuery, "CACHE Rubygem Load"] }.each do |mode, (type, message)|
  probe = mode
  reads = 0
  begin
    get.call("/stats")
    raise "#{mode} did not fail"
  rescue ActionView::Template::Error => e
    cause = e.cause
    raise unless cause.is_a?(type) && cause.message.include?(message) && reads == 1
    puts "PASS: #{mode} failed on the first row with #{cause.class}"
  end
end
probe = nil

started = Concurrent::Event.new
reading = Concurrent::Event.new
rankings_ready = Concurrent::Event.new
release = Concurrent::Event.new
User.singleton_class.prepend(Module.new do
  define_method(:count) do |*args|
    started.set
    raise "Timed out waiting for release" unless release.wait(10)
    super(*args)
  end
end)
StatsPage.prepend(Module.new do
  define_method(:users) do
    reading.set
    super()
  end
end)
StatsPage::Rankings.singleton_class.prepend(Module.new do
  define_method(:new) { |*args| super(*args).tap { rankings_ready.set } }
end)

request = Thread.new { get.call("/stats") }
begin
  raise "User count did not start" unless started.wait(5)
  raise "ERB never reached the pending users node" unless reading.wait(5)
  raise "Rankings did not finish while ERB waited" unless rankings_ready.wait(5)
  raise "Request completed despite the pending node" unless request.alive?
ensure
  release.set
  request.value
end
puts "PASS: ERB reached the pending count; rankings finished without a view read; releasing count completed HTTP 200"

joined = Concurrent::Event.new
page_type = Class.new(StatsPage) do
  fetch :totals, after: %i[gems users] do |gems, users|
    joined.set
    [gems, users]
  end
end
page = page_type.start(page: 1)
raise "Dependent field required a view read" unless joined.wait(5)
raise "Incorrect dependent values" unless page.totals == [Rubygem.total_count, User.count]
puts "PASS: both parents fed a dependent node before its first read"
