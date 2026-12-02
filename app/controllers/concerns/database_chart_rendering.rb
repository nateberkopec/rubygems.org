# frozen_string_literal: true

module DatabaseChartRendering
  def relation_space
    @schema = params[:schema] || "public"
    @relation = params[:relation]
    @title = @relation
    page = DatabaseMetricsPage::Relation.start(database: @database, relation: @relation, schema: @schema)
    @chart_data = [series("Size", page.samples)]
  end

  def cpu_usage
    metric_chart("CPU", :cpu_usage, round: true)
  end

  def connection_stats
    metric_chart("Connections", :connection_stats)
  end

  def replication_lag_stats
    metric_chart("Lag", :replication_lag_stats)
  end

  def free_space_stats
    metric_chart("Free Space", :free_space_stats, options: { duration: 14.days, period: 1.hour })
  end

  def load_stats
    unit = @database.system_stats_provider == :gcp ? "Ops" : "IOPS"
    page = DatabaseMetricsPage::Load.start(database: @database, options: system_params)
    render_page(page) { |data| render json: [series("Read #{unit}", data.reads), series("Write #{unit}", data.writes)] }
  end

  private

  def metric_chart(label, metric, options: system_params, round: false)
    page = DatabaseMetricsPage::Metric.start(database: @database, metric:, options:, round:)
    render_page(page) { |data| render json: [series(label, data.samples)] }
  end

  def series(name, samples)
    { name:, data: samples, library: chart_library_options }
  end
end
