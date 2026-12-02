# frozen_string_literal: true

require "rack/mock"

abort "Run in test with STATS_GRAPH_ASYNC=1" unless Rails.env.test? && ENV["STATS_GRAPH_ASYNC"] == "1"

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
raise "Fetched an unused maximum" if sql.size.times.any? { sql.pop.include?("MAX(count)") }
puts "PASS: empty leaderboard skipped its dependent MAX query"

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
RenderQueryGuard.singleton_class.prepend(Module.new do
  define_method(:check) do |template, &render|
    Rubygem.find_by!(name: first_name) if probe == :cached
    super(template, &render)
  end
end)

{ owners: [NoMethodError, "owners"], query: [RenderQueryGuard::UndeclaredQuery, "Rubygem Load"],
  cached: [RenderQueryGuard::UndeclaredQuery, "CACHE Rubygem Load"] }.each do |mode, (type, message)|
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
maximum_ready = Concurrent::Event.new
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
GemDownload.singleton_class.prepend(Module.new do
  define_method(:most_downloaded_gem_count) { super().tap { maximum_ready.set } }
end)

request = Thread.new { get.call("/stats") }
begin
  raise "User count did not start" unless started.wait(5)
  raise "ERB never reached the pending users node" unless reading.wait(5)
  raise "Dependent MAX did not finish before ERB asked for it" unless maximum_ready.wait(5)
  raise "Request completed despite the pending node" unless request.alive?
ensure
  release.set
  request.value
end
puts "PASS: ERB reached the pending count; the dependent MAX finished without a view read; releasing count completed HTTP 200"
