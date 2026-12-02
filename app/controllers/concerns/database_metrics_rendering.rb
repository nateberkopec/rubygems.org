# frozen_string_literal: true

module DatabaseMetricsRendering
  def queries
    @title = "Queries"
    @sort = params[:sort] if %w[average_time calls].include?(params[:sort])
    @min_average_time = params[:min_average_time]&.to_i
    @min_calls = params[:min_calls]&.to_i
    @user = params[:user]&.to_s
    @link_user = !@user
    @link_options = { sort: @sort }
    prepare_time_window if @historical_query_stats_enabled
    prepare_query_rows
    @debug = params[:debug].present?
    response.headers["Cache-Control"] = "must-revalidate, no-store, no-cache, private"
    render(layout: false, partial: "queries_table", locals: { queries: @query_stats, xhr: true }) if request.xhr?
  end

  def show_query
    @query_hash = parse_query_hash
    page = DatabaseMetricsPage::Query.start(database: @database, hash: @query_hash, user: @user, details: @show_details)
    return render_text("Unknown query", status: :not_found) unless page.statistic
    @query = page.statistic.fetch(:query)
    @title = @query.truncate(70)
    @explainable_query = @query if @database.send(:explainable?, @query)
    prepare_query_charts(page.history) if @show_details
    @tables = page.tables
    return if @tables.empty?
    @row_counts = page.row_counts
    indexes, @indexes_timeout = page.indexes
    @indexes_by_table = indexes.group_by { |i| i[:table] }
  end

  private

  def prepare_time_window
    @start_at = params[:start_at] ? parse_time(:start_at) : 24.hours.ago
    @end_at = parse_time(:end_at) if params[:end_at]
  end

  def parse_time(key)
    time = Time.zone.parse(params[key])
    @error = true unless time
    @link_options[key] = time.utc.iso8601 if time
    time
  rescue ArgumentError
    @error = true
    nil
  end

  def prepare_query_rows
    load_stats = !@historical_query_stats_enabled || request.xhr?
    options = { historical: true, start_at: @start_at, end_at: @end_at, sort: @sort, min_average_time: @min_average_time, min_calls: @min_calls }
    check_tables = !@historical_query_stats_enabled && !request.xhr?
    page = DatabaseMetricsPage::Queries.start(database: @database, options:, user: @user, load_stats:, check_tables:)
    @query_stats = page.rows
    if load_stats
      @suggested_indexes_by_query = page.suggestions
      @suggested_indexes = @database.suggested_indexes(suggested_indexes_by_query: @suggested_indexes_by_query)
      @query_stats_by_query = @query_stats.index_by { |q| q[:query] }
    end
    @database = page
  end

  def parse_query_hash
    hash = params[:query_hash].to_s
    return hash.to_i if params[:v] != "2" && /\A-?\d{1,19}\z/.match?(hash)
    [hash].pack("H16").unpack1("q>") if /\A[0-9a-f]{16}\z/.match?(hash)
  end

  def prepare_query_charts(rows)
    @chart_data = query_chart(rows, "Total Time") { |row| row[:total_time].round }
    @chart2_data = query_chart(rows, "Average Time") { |row| row[:average_time].round(1) }
    @chart3_data = query_chart(rows, "Calls") { |row| row[:calls] }
    @origins = rows.group_by { |row| row[:origin].to_s }.transform_values(&:size)
    @total_count = rows.size
  end

  def query_chart(rows, name)
    [name:, data: rows.map { |row| [row[:captured_at].change(sec: 0), yield(row)] }, library: chart_library_options]
  end
end
