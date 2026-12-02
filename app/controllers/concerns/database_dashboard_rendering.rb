# frozen_string_literal: true

module DatabaseDashboardRendering
  include DatabaseOverviewRendering
  include DatabaseMetricsRendering
  include DatabaseChartRendering

  def space
    @title = "Space"
    @days = (params[:days] || 7).to_i
    @only_tables = params[:tables].present?
    page = DatabaseDashboardPage::Space.start(database: @database, tables: @only_tables, days: @days, across: params[:across].to_s.split(","))
    @database_size = page.database_size
    @relation_sizes, @sizes_timeout = page.sizes
    @space_stats_enabled = page.space_stats
    sort_relations(page)

    @header_options = @only_tables ? { tables: "t" } : {}

    @unused_indexes = page.unused_indexes
    @unused_index_names = @unused_indexes.pluck(:index).to_set
    @unused_indexes = @unused_indexes.select { |r| r[:size_bytes] >= @database.unused_index_bytes }
    @show_migrations = PgHero.show_migrations
    @index_bloat = []
    @database = page
  end

  def tune
    @title = "Tune"
    @page = DatabaseDashboardPage::Tune.start(database: @database, autovacuum: params[:autovacuum])
    @settings = @page.settings
    @autovacuum_settings = @page.autovacuum_settings
  end

  def live_queries
    @title = "Live Queries"
    page = DatabaseDashboardPage::LiveQueries.start(database: @database, state: params[:state])
    @running_queries = page.running_queries
    @vacuum_progress = page.vacuum_progress
  end

  def index_bloat
    @title = "Index Bloat"
    @index_bloat = DatabaseDashboardPage::IndexBloat.start(database: @database).rows
    @show_sql = params[:sql]
  end

  def maintenance
    @title = "Maintenance"
    @maintenance_info = DatabaseDashboardPage::Maintenance.start(database: @database).rows
    @time_zone = PgHero.time_zone
    @show_dead_rows = params[:dead_rows]
  end

  def connections
    @title = "Connections"
    connections = DatabaseDashboardPage::Connections.start(database: @database).rows

    @total_connections = connections.count
    @connection_sources = group_connections(connections, %i[database user source ip])
    @connections_by_database = group_connections_by_key(connections, :database)
    @connections_by_user = group_connections_by_key(connections, :user)

    return unless params[:security]
    connections.each do |connection|
      connection[:ssl_status] =
        if connection[:ssl]
          "SSL"
        elsif connection[:database].blank?
          "Internal Process"
        elsif !connection[:ip] && connection[:state]
          "Socket"
        else
          "No SSL"
        end
    end

    @connections_by_ssl_status = group_connections_by_key(connections, :ssl_status)
  end

  private

  def sort_relations(page)
    if @space_stats_enabled
      space_growth = page.growth
      @growth_bytes_by_relation = space_growth.to_h { |r| [[r[:schema], r[:relation]], r[:growth_bytes]] }
      if params[:sort] == "growth"
        @relation_sizes.sort_by! do |r|
          s = @growth_bytes_by_relation[[r[:schema], r[:relation]]]
          [s ? 0 : 1, -s.to_i, r[:schema], r[:relation]]
        end
      end
    end

    @relation_sizes.sort_by! { |r| r[:relation] || r[:table] } if params[:sort] == "name"
  end
end
