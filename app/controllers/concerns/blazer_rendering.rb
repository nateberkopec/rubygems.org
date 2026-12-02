# frozen_string_literal: true

module BlazerRendering
  module Queries
    def render(...)
      if action_name == "run" && @checks.is_a?(ActiveRecord::Relation) && show_result_checks?
        @checks = BlazerPage::Result.start(scope: @checks).checks
      end
      super
    end

    def schema
      @schema = BlazerPage::Schema.start(source: @data_source).rows
    end

    def tables
      render_page(BlazerPage::Tables.start(source: @data_source)) { |page| render json: page.rows }
    end

    def home
      page = BlazerPage::Home.start(user: blazer_user, filter: params[:filter], limit: 1000)
      @queries, @more = page.queries
      @dashboards = page.dashboards
    end

    def show
      super
      @editable = @query.editable?(blazer_user)
    end

    def edit
      @page = BlazerPage::QueryForm.start(query: @query)
    end

    private

    def show_result_checks?
      request.format.html? && @success && !@error && !@cohort_analysis && !@only_chart
    end

    def set_queries(limit = nil)
      @queries, @more = BlazerPage::Directory.start(user: blazer_user, filter: params[:filter], limit:).queries
    end

    def render_errors(resource)
      @page = BlazerPage::QueryForm.start(query: resource) if resource.persisted?
      super
    end
  end

  module Dashboards
    def show
      @queries = BlazerPage::Dashboard.start(dashboard: @dashboard).saved_queries
      @queries.each do |query|
        @success = process_vars(query.statement_object)
      end
      @bind_vars ||= []

      @smart_vars = {}
      @sql_errors = []
      @data_sources = @queries.map { |q| Blazer.data_sources[q.data_source] }.uniq
      prepare_smart_variables

      add_cohort_analysis_vars if @queries.any?(&:cohort_analysis?)
    end

    def new
      super
      prepare_form
    end

    def edit
      prepare_form
    end

    private

    def prepare_smart_variables
      @bind_vars.each do |var|
        @data_sources.each do |data_source|
          smart_var, error = parse_smart_variables(var, data_source)
          (@smart_vars[var] ||= []).concat(smart_var).uniq! if smart_var
          @sql_errors << error if error
        end
      end
    end

    def variable_params(resource, var_params = nil)
      return super unless resource.equal?(@dashboard) && (@page || action_name == "show")
      queries = @page ? @page.saved_queries : @queries
      (var_params || request.query_parameters).slice(*queries.flat_map(&:variables).uniq)
    end

    def prepare_form
      @page = BlazerPage::DashboardForm.start(dashboard: @dashboard)
    end

    def render_errors(resource)
      prepare_form
      super
    end
  end

  module Checks
    def index
      @checks = BlazerPage::Checks.start(search: params[:q]).rows
    end

    def new
      super
      @page = BlazerPage::Choices.start
    end

    def edit
      @page = BlazerPage::Choices.start
    end

    private

    def render_errors(resource)
      @page = BlazerPage::Choices.start
      super
    end
  end
end
