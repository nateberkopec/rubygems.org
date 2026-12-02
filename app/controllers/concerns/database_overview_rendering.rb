# frozen_string_literal: true

module DatabaseOverviewRendering
  def index
    @title = "Overview"
    @extended = params[:extended]
    page = DatabaseDashboardPage::Overview.start(database: @database, replica: @replica, stats: @query_stats_enabled, extended: @extended,
                                                min_time: (params[:min_average_time] || 20).to_f, min_calls: (params[:min_calls] || 50).to_i)
    prepare_activity(page)
    prepare_catalog(page)
    prepare_query_stats(page)
    prepare_cache_rates(page) if @extended
    @show_migrations = PgHero.show_migrations
    @database = page
  end

  private

  def prepare_activity(page)
    if @replica
      @replication_lag = page.replication_lag
      @good_replication_lag = @replication_lag ? @replication_lag < 5 : true
    else
      @inactive_replication_slots = page.replication_slots.reject { |r| r[:active] }
    end

    @autovacuum_queries, @long_running_queries = page.long_running_queries.partition { |q| q[:backend_type] == "autovacuum worker" }

    connection_states = page.connection_states
    @total_connections = connection_states.values.sum
    @idle_connections = connection_states["idle in transaction"].to_i

    @good_total_connections = @total_connections < @database.total_connections_threshold
    @good_idle_connections = @idle_connections < 100
  end

  def prepare_catalog(page)
    @transaction_id_danger = page.transaction_id_danger

    sequences, @sequences_timeout = page.sequences
    @readable_sequences, @unreadable_sequences = sequences.partition { |s| s[:readable] }

    @sequence_danger = @database.sequence_danger(threshold: (params[:sequence_threshold] || 0.9).to_f, sequences: @readable_sequences)

    @indexes, @indexes_timeout = page.indexes
    @invalid_indexes = @database.invalid_indexes(indexes: @indexes)
    @invalid_constraints = page.invalid_constraints
    @duplicate_indexes = @database.duplicate_indexes(indexes: @indexes)
  end

  def prepare_query_stats(page)
    if @query_stats_enabled
      @query_stats = page.query_stats
      @slow_queries = @database.slow_queries(query_stats: @query_stats)
      @suggested_indexes_by_query = page.suggestions
      @suggested_indexes = @database.suggested_indexes(suggested_indexes_by_query: @suggested_indexes_by_query)
      @query_stats_by_query = @query_stats.index_by { |q| q[:query] }
      @debug = params[:debug].present?
    else
      @query_stats_available = page.stats_available
      @query_stats_extension_enabled = page.stats_extension if @query_stats_available
      @suggested_indexes = []
    end
  end

  def prepare_cache_rates(page)
    @index_hit_rate = page.index_hit_rate || 0
    @table_hit_rate = page.table_hit_rate || 0
    threshold = @database.cache_hit_rate_threshold / 100.0
    @good_cache_rate = @table_hit_rate >= threshold && @index_hit_rate >= threshold
    @unused_indexes = page.unused_indexes
  end
end
