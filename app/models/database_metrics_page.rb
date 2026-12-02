# frozen_string_literal: true

module DatabaseMetricsPage
  class Relation < ViewGraph
    fetch :samples do |database:, schema:, relation:|
      database.relation_space_stats(relation, schema:).map { |row| [row[:captured_at].change(sec: 0), row[:size_bytes].to_i] }
    end
  end

  def self.rounded(samples)
    samples.map { |time, value| [time, value&.round] }
  end

  class Metric < ViewGraph
    fetch :samples, connection: false do |database:, metric:, options:, round:|
      samples = database.public_send(metric, **options)
      round ? DatabaseMetricsPage.rounded(samples) : samples
    end
  end

  class Load < ViewGraph
    fetch(:reads, connection: false) { |database:, options:| DatabaseMetricsPage.rounded(database.read_iops_stats(**options)) }
    fetch(:writes, connection: false) { |database:, options:| DatabaseMetricsPage.rounded(database.write_iops_stats(**options)) }
  end

  class Queries < DatabaseDashboardPage::Display
    fetch :rows do |database:, options:, load_stats:, user:, **|
      next [] unless load_stats
      rows = database.query_stats(**options)
      user ? rows.select { |row| row[:user] == user } : rows
    end
    fetch :indexes do |database:, load_stats:, **|
      DatabaseDashboardPage.with_timeout { database.indexes } if load_stats && database.suggested_indexes_enabled?
    end
    fetch :suggestions, after: %i[rows indexes] do |rows, indexes, database:, **|
      next {} unless indexes && !indexes.last
      queries = rows.select { |row| row[:average_time] >= 0 && row[:calls] >= 0 }
      database.suggested_indexes_by_query(query_stats: queries, indexes: indexes.first)
    end
    fetch(:query_stats_table_exists?) { |database:, check_tables:, **| database.query_stats_table_exists? if check_tables }
    fetch(:queries_table_exists?, after: :query_stats_table_exists?) { |exists, database:, **| database.queries_table_exists? if exists }
  end

  class Query < ViewGraph
    fetch :statistic do |database:, hash:, user:, **|
      database.query_stats(historical: true, user:, query_hash: hash, start_at: 24.hours.ago).first if hash
    end
    fetch :history, after: :statistic do |stat, database:, details:, hash:, user:|
      database.query_hash_stats(hash, user:) if stat && details
    end
    fetch :tables, after: :statistic do |stat, **|
      next [] unless stat && defined?(PgQuery)
      PgQuery.parse(stat[:query]).tables.sort
    rescue PgQuery::ParseError
      []
    end
    fetch :row_counts, after: :tables do |tables, database:, **|
      database.table_stats(table: tables).to_h { |row| [row[:table], row[:estimated_rows]] } if tables.present?
    end
    fetch :indexes, after: :tables do |tables, database:, **|
      DatabaseDashboardPage.with_timeout { database.indexes } if tables.present?
    end
  end
end
