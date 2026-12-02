# frozen_string_literal: true

module DatabaseDashboardPage
  def self.with_timeout
    [yield, false]
  rescue ActiveRecord::LockWaitTimeout, ActiveRecord::QueryCanceled
    [[], true]
  end

  class Display < ViewGraph
    input :database
    delegate :name, :id, :replica?, :quote_ident, :filter_data, :server_version_num, :unused_index_bytes, :cache_hit_rate_threshold,
             :slow_query_calls, :slow_query_ms, to: :database
  end

  class Overview < Display
    fetch(:replication_lag) { |database:, replica:, **| database.replication_lag if replica }
    fetch(:replication_slots) { |database:, replica:, **| database.replication_slots unless replica }
    fetch(:long_running_queries) { |database:, **| database.long_running_queries }
    fetch(:connection_states) { |database:, **| database.connection_states }
    fetch :connection_sources, after: :connection_states do |states, database:, **|
      database.connection_sources if states.values.sum >= database.total_connections_threshold
    end
    fetch(:transaction_id_danger) { |database:, **| database.transaction_id_danger(threshold: 1_500_000_000) }
    fetch(:sequences) { |database:, **| DatabaseDashboardPage.with_timeout { database.sequences } }
    fetch :indexes, after: :sequences do |(_, timeout), database:, **|
      timeout ? [[], true] : DatabaseDashboardPage.with_timeout { database.indexes }
    end
    fetch(:invalid_constraints) { |database:, **| database.invalid_constraints }
    fetch(:query_stats) { |database:, stats:, **| database.query_stats(historical: true, start_at: 3.hours.ago) if stats }
    fetch(:suggested_indexes_enabled?) { |database:, **| database.suggested_indexes_enabled? }
    fetch :suggestions, after: %i[query_stats indexes suggested_indexes_enabled?] do |queries, (indexes, timeout), enabled, **inputs|
      next {} unless queries && enabled && !timeout
      slow = queries.select { |q| q[:average_time] >= inputs.fetch(:min_time) && q[:calls] >= inputs.fetch(:min_calls) }
      inputs.fetch(:database).suggested_indexes_by_query(query_stats: slow, indexes:)
    end
    fetch(:stats_available) { |database:, stats:, **| database.query_stats_available? unless stats }
    fetch(:stats_extension, after: :stats_available) { |available, database:, **| database.query_stats_extension_enabled? if available }
    fetch(:index_hit_rate) { |database:, extended:, **| database.index_hit_rate if extended }
    fetch(:table_hit_rate) { |database:, extended:, **| database.table_hit_rate if extended }
    fetch(:unused_indexes) { |database:, extended:, **| database.unused_indexes(max_scans: 0, min_size: database.unused_index_bytes) if extended }
  end

  class Space < Display
    fetch(:database_size) { |database:, **| database.database_size }
    fetch(:sizes) { |database:, tables:, **| DatabaseDashboardPage.with_timeout { tables ? database.table_sizes : database.relation_sizes } }
    fetch(:space_stats) { |database:, tables:, **| !tables && database.space_stats_enabled? }
    fetch :growth, after: %i[sizes space_stats] do |(rows, _), enabled, database:, days:, **|
      database.space_growth(days:, relation_sizes: rows) if enabled
    end
    fetch(:unused_indexes) { |database:, across:, **| database.unused_indexes(max_scans: 0, across:) }
    fetch :replicating?, after: :unused_indexes do |rows, database:, **|
      database.replicating? if rows.any? { |r| r[:size_bytes] >= database.unused_index_bytes }
    end
  end

  class Tune < ViewGraph
    fetch(:settings) { |database:, **| database.settings }
    fetch(:server_version) { |database:, **| database.server_version }
    fetch(:autovacuum_settings) { |database:, autovacuum:| database.autovacuum_settings if autovacuum }
    fetch :vacuum_cost, after: :autovacuum_settings do |settings, database:, **|
      database.vacuum_settings[:vacuum_cost_limit] if settings && settings[:autovacuum_vacuum_cost_limit] == "-1"
    end
  end

  class LiveQueries < ViewGraph
    fetch :running_queries do |database:, state:|
      rows = database.running_queries(all: true)
      state ? rows.select { |row| row[:state] == state } : rows
    end
    fetch(:vacuum_progress) { |database:, **| database.vacuum_progress.index_by { |row| row[:pid] } }
  end

  class Maintenance < ViewGraph
    fetch(:rows) { |database:| database.maintenance_info }
  end

  class IndexBloat < ViewGraph
    fetch(:rows) { |database:| database.index_bloat }
  end

  class Connections < ViewGraph
    fetch(:rows) { |database:| database.connections }
  end
end
