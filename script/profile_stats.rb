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

def report_times(times)
  times.sort!
  puts format("requests=%d p50_ms=%.2f p95_ms=%.2f", times.size, times[(0.50 * times.size).ceil - 1], times[(0.95 * times.size).ceil - 1])
end

clients = Integer(ENV.fetch("CLIENTS", 1))
count = Integer(ENV.fetch("SAMPLES", 100))
10.times { fetch.call("/stats") }

if clients > 1
  gate = Concurrent::CyclicBarrier.new(clients)
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  threads = Array.new(clients) do
    Thread.new do
      gate.wait
      Array.new(count) do
        before = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        fetch.call("/stats")
        (Process.clock_gettime(Process::CLOCK_MONOTONIC) - before) * 1000
      end
    end
  end
  times = threads.flat_map(&:value)
  elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  report_times(times)
  puts format("clients=%d requests/sec=%.1f", clients, times.size / elapsed)
  exit
end

events = Queue.new
record = lambda do |event|
  events << [event, Thread.current] unless %w[SCHEMA TRANSACTION].include?(event.payload[:name])
end

samples = ActiveSupport::Notifications.subscribed(record, "sql.active_record") do
  Array.new(count) do
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    fetch.call("/stats")
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    queries = []
    queries << events.pop until events.empty?
    peak = queries.map { |q, _| queries.count { |other, _| other.time <= q.time && q.time < other.end } }.max
    { ms: elapsed * 1000, queries: queries.size, workers: queries.count { |_, thread| thread != Thread.current }, peak: }
  end
end

report_times(samples.pluck(:ms))
%i[queries workers peak].each { |key| puts "#{key}/request=#{samples.pluck(key).tally}" }
