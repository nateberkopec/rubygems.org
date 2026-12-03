# frozen_string_literal: true

module JobDashboardRendering
  module Frontends
    def static
      path = GoodJob::FrontendsController::STATIC_ASSETS.dig(params[:format].to_sym, params[:name].to_sym)
      raise ActionController::RoutingError, "Not Found" unless path

      render_asset StaticFilePage.start(path:)
    end

    def module
      raise ActionController::RoutingError, "Not Found" unless params[:format] == "js"

      render_asset JobDashboardPage::ModuleAsset.start(name: params[:name].to_sym)
    end

    private

    def render_asset(page)
      render_page(page) { render body: page.body, content_type: request.format.to_s }
    end
  end

  module Jobs
    def index
      render_page JobDashboardPage::Index.start(filter: GoodJob::JobsFilter.new(params))
    end

    def show
      super
      render_page JobDashboardPage::Executions.start(job: @job)
    end
  end

  module Metrics
    def primary_nav
      render_page JobDashboardPage::Navigation.start do |page|
        render json: {
          jobs_count: number_to_human(page.jobs_count),
          batches_count: number_to_human(page.batches_count),
          cron_entries_count: number_to_human(page.cron_entries_count),
          processes_count: number_to_human(page.processes_count)
        }
      end
    end

    def job_status
      filter = GoodJob::JobsFilter.new(params)
      scope = filter.filtered_query(params.except(:state))
      render_page(JobDashboardPage::States.start(scope:)) { |page| render json: page.counts.transform_values { |count| number_with_delimiter(count) } }
    end
  end

  module Batches
    def index
      super
      @filter = JobDashboardPage::Batches.start(filter: @filter) if GoodJob::BatchRecord.migrated?
    end

    def show
      super
      @batch = JobDashboardPage::Batch.start(batch: @batch)
    end
  end

  module CronEntries
    def index
      super
      @cron_entries = JobDashboardPage::Cron.start(entries: @cron_entries).rows
    end

    def show
      super
      @jobs_filter = JobDashboardPage::JobList.start(filter: @jobs_filter)
    end
  end

  module Performances
    def show
      super
      @performances = JobDashboardPage::Rows.start(scope: @performances).records unless @needs_upgrade
    end
  end

  module Processes
    def index
      super
      @processes = JobDashboardPage::Rows.start(scope: @processes).records
    end
  end
end
