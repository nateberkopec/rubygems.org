# frozen_string_literal: true

require "digest"
require "rack/mock"

abort "Use a local test database" unless Rails.env.test?

request = Rack::MockRequest.new(Rails.application)
fetch = lambda do |path|
  response = request.get(path, "HTTP_HOST" => "localhost")
  raise "#{path}: HTTP #{response.status}" unless response.status == 200
  response.body
end

["/stats", "/stats?page=2", "/stats?page=3", "/stats?page=10"].each do |path|
  main = Nokogiri::HTML(fetch.call(path)).at_css("main")
  puts "#{path} main=#{Digest::SHA256.hexdigest(main.to_html)} rows=#{main.css('[data-testid=stats-graph-gem-meter]').size}"
end

10.times { fetch.call("/stats") }
queries = Queue.new
record = ->(event) { queries << event.payload[:name] unless %w[SCHEMA TRANSACTION].include?(event.payload[:name]) }
ActiveSupport::Notifications.subscribed(record, "sql.active_record") { fetch.call("/stats") }
puts "queries/request=#{queries.size}"

count = Integer(ENV.fetch("SAMPLES", 100))
raise ArgumentError, "SAMPLES must be positive" unless count.positive?
samples = Array.new(count) do
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  fetch.call("/stats")
  (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000
end.sort
puts format("requests=%d p50_ms=%.2f p95_ms=%.2f", count, samples[(count * 0.50).ceil - 1], samples[(count * 0.95).ceil - 1])
