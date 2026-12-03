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
StatsRankings::GemRow.prepend(Module.new do
  define_method(:downloads) do
    reads += 1
    case probe
    when :owners then public_send(probe)
    when :query, :cached then Rubygem.find_by!(name:)
    when :late then ViewGraph.new.fetch(:late) { User.count }
    end
    super()
  end
end)
StatsController.before_action { Rubygem.find_by!(name: first_name) if probe == :cached }

{ owners: [NoMethodError, "owners"], query: [ViewGraph::RenderGuard::UndeclaredQuery, "Rubygem Load"],
  cached: [ViewGraph::RenderGuard::UndeclaredQuery, "CACHE Rubygem Load"],
  late: [ViewGraph::RenderGuard::LateStart, "ViewGraph started during render"] }.each do |mode, (type, message)|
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
reader = Module.new do
  define_method(:users) do
    reading.set
    super()
  end
end
StatsController.prepend(Module.new do
  define_method(:index) do
    super()
    page.singleton_class.prepend(reader)
  end
end)
StatsRankings.singleton_class.prepend(Module.new do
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
page = ViewGraph.new
page.fetch(:gems) { Rubygem.total_count }
page.fetch(:users) { User.count }
page.fetch :totals, after: %i[gems users] do |gems, users|
  joined.set
  [gems, users]
end
raise "Dependent field required a view read" unless joined.wait(5)
raise "Incorrect dependent values" unless page.totals == [Rubygem.total_count, User.count]
puts "PASS: both parents fed a dependent node before its first read"

attempts = Concurrent::AtomicFixnum.new
skipped = Concurrent::Event.new
independent = Concurrent::Event.new
failing_page = Class.new(ViewGraph) do
  fetch :missing do
    attempts.increment
    Rubygem.find_by!(name: nil)
  end
  fetch(:independent) { Rubygem.count.tap { independent.set } }
  fetch(:joined, after: %i[independent missing]) { skipped.set }
end.start
raise "Sibling did not finish independently" unless independent.wait(5)
%i[joined missing joined].each do |field|
  failing_page.public_send(field)
  raise "#{field} did not propagate the failed lookup"
rescue ActiveRecord::RecordNotFound => e
  raise unless e.model == "Rubygem"
end
raise "Failed fetch ran again" unless attempts.value == 1
raise "Dependent ran after a failed prerequisite" if skipped.set?
raise "Sibling result was lost" unless failing_page.independent == Rubygem.count
raise "Failed graph retained a database lease" unless ActiveRecord::Base.connection_pool.stat[:busy].zero?
puts "PASS: failed lookup preserved its exception, skipped its dependent, did not retry, and released its lease"

caller_thread = Thread.current
entered = Concurrent::Event.new
release_io = Concurrent::Event.new
io_page = Class.new(ViewGraph) do
  input :allowed? do |allow:|
    raise "Policy ran off the caller thread" unless Thread.current == caller_thread
    allow
  end
  fetch :body, after: :allowed?, connection: false do |allowed, **|
    next unless allowed
    entered.set
    raise "I/O was never released" unless release_io.wait(5)
    "image"
  end
end
raise "Denied request performed I/O" unless io_page.start(allow: false).body.nil? && !entered.set?
page = io_page.start(allow: true)
begin
  raise "I/O waited for its field reader" unless entered.wait(5)
  raise "I/O held a database connection" unless ActiveRecord::Base.connection_pool.stat[:busy].zero?
ensure
  release_io.set
end
raise "Lost I/O result" unless page.body == "image"
puts "PASS: the caller decided access; only the allowed request started I/O, with no database lease"
