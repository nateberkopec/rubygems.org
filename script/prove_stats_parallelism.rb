# frozen_string_literal: true

require "pg"
require "rack/mock"

abort "Use a local test database" unless Rails.env.test?

pool = ActiveRecord::Base.connection_pool
limit = [pool.max_connections, ENV["VIEW_GRAPH_CONNECTIONS"]&.to_i, 4].compact.min
get = -> { Rack::MockRequest.new(Rails.application).get("/stats", "HTTP_HOST" => "localhost").status }
raise "Warmup failed" unless get.call == 200
observer = PG.connect(pool.with_connection { |conn| conn.raw_connection.conninfo_hash.compact })
key = observer.backend_pid
marker = "stats_probe_#{key}"
fields = {
  'SELECT COUNT(*) FROM "rubygems"' => "gems",
  'SELECT COUNT(*) FROM "users"' => "users",
  'SELECT "gem_downloads"."count" FROM' => "downloads",
  "SELECT ranked.*," => "rankings"
}.freeze
transform = lambda do |sql, _|
  field = fields.find { |prefix, _name| sql.start_with?(prefix) }&.last
  next sql unless field
  "/* #{marker}:#{field} */ WITH gate AS MATERIALIZED (SELECT pg_advisory_xact_lock_shared(#{key})) SELECT q.* FROM gate CROSS JOIN (#{sql}) q"
end

render_gate = Concurrent::Event.new
ViewGraph::RenderGuard.singleton_class.prepend(Module.new do
  define_method(:check) do |template, &render|
    raise "Timed out holding ERB" unless render_gate.wait(10)
    super(template, &render)
  end
end)

observer.exec_params("SELECT pg_advisory_lock($1::bigint)", [key])
ActiveRecord.query_transformers << transform
request = Thread.new { get.call }
begin
  deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 5
  loop do
    rows = observer.exec_params(<<~SQL.squish, ["/* #{marker}:%"]).to_a
      SELECT pid, split_part(split_part(query, ':', 2), ' ', 1) AS field
      FROM pg_stat_activity
      WHERE datname = current_database() AND state = 'active' AND wait_event = 'advisory' AND query LIKE $1
      ORDER BY field
    SQL
    if rows.size == limit
      raise "Duplicate backend or field: #{rows}" unless rows.pluck("pid").uniq.size == limit && rows.pluck("field").uniq.size == limit
      stat = pool.stat
      raise "Unexpected checkout count: #{stat}" unless stat[:busy] == limit
      puts "#{rows.to_h { |row| [row.fetch('field'), row.fetch('pid')] }} busy=#{stat[:busy]}/#{stat[:size]} waiting=#{stat[:waiting]}"
      break
    end
    raise "Expected #{limit} simultaneous queries; saw #{rows}" if rows.size > limit || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
    sleep 0.01
  end
ensure
  observer.exec_params("SELECT pg_advisory_unlock($1::bigint)", [key])
  observer.close
  render_gate.set
  begin
    raise "Request failed" unless request.value == 200
  ensure
    ActiveRecord.query_transformers.delete(transform)
  end
end
raise "Connection not returned: #{pool.stat}" unless pool.stat[:busy].zero?
puts "No view read was needed to start these queries; HTTP 200; all connections returned"
