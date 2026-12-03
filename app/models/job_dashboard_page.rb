# frozen_string_literal: true

module JobDashboardPage
  class ModuleAsset < ViewGraph
    fetch :body, connection: false do |name:|
      path = GoodJob::FrontendsController.js_modules[name] || raise(ActionController::RoutingError, "Not Found")
      File.read(path)
    end
  end

  class JobList < ViewGraph
    input :filter
    delegate :state_names, :to_params, to: :filter
    fetch(:queues) { |filter:| filter.queues }
    fetch(:job_classes) { |filter:| filter.job_classes }
    fetch(:records) { |filter:| filter.records.to_a }
    fetch(:filtered_count) { |filter:| filter.filtered_count }
    delegate :last, to: :records
  end

  class Index < JobList
    fetch(:chart) { |filter:| GoodJob::ScheduledByQueueChart.new(filter).data }
  end

  class Executions < ViewGraph
    fetch :records do |job:|
      scope = job.discrete? ? job.discrete_executions : job.executions.includes_advisory_locks
      scope.to_a.reverse
    end
  end

  class Batches < ViewGraph
    input :filter
    delegate :to_params, to: :filter
    delegate :last, to: :records

    fetch(:batches) { |filter:| filter.records.except(:includes).to_a }
    fetch :records, after: :batches do |batches, **|
      counts = GoodJob::Job.where(batch_id: batches.map(&:id)).group(:batch_id).count
      batches.map { |batch| BatchRow.new(batch, counts.fetch(batch.id, 0), batch.properties) }
    end
  end

  BatchRow = Data.define(:batch, :job_count, :properties) do
    delegate :to_model, :id, :on_finish, :description, :created_at, :enqueued_at, :discarded_at, :finished_at, :to_param, to: :batch
  end

  class Batch < ViewGraph
    input :batch
    delegate :id, :description, to: :batch
    fetch(:display_attributes) { |batch:| batch.display_attributes }
    fetch(:jobs) { |batch:| batch.jobs.includes_advisory_locks.preload(:executions).to_a }
    fetch(:callback_jobs) { |batch:| batch.callback_jobs.includes_advisory_locks.preload(:executions).to_a }
  end

  class CronRow < GoodJob::CronEntry
    attr_reader :last_job

    def initialize(entry, latest, settings)
      super(entry.params)
      @last_job = latest
      @enabled = if settings.nil?
                   true
                 elsif enabled_by_default?
                   Array(settings[GoodJob::Setting::CRON_KEYS_DISABLED]).exclude?(key.to_s)
                 else
                   Array(settings[GoodJob::Setting::CRON_KEYS_ENABLED]).include?(key.to_s)
                 end
      @next_time = next_at
    end

    delegate :model_name, to: "GoodJob::CronEntry"
    def enabled? = @enabled
    def next_at = defined?(@next_time) ? @next_time : super
  end

  class Cron < ViewGraph
    fetch :latest do |entries:|
      GoodJob::Job.where(cron_key: entries.map(&:key)).select("DISTINCT ON (cron_key) good_jobs.*")
        .order(Arel.sql("cron_key, cron_at DESC NULLS LAST")).index_by(&:cron_key)
    end
    fetch :settings do
      if GoodJob::Setting.migrated?
        keys = [GoodJob::Setting::CRON_KEYS_ENABLED, GoodJob::Setting::CRON_KEYS_DISABLED]
        GoodJob::Setting.where(key: keys).pluck(:key, :value).to_h
      end
    end
    fetch :rows, after: %i[latest settings] do |latest, settings, entries:|
      entries.map { |entry| CronRow.new(entry, latest[entry.key.to_s], settings) }
    end
  end

  class Navigation < ViewGraph
    fetch(:jobs_count) { GoodJob::Job.count }
    fetch(:batches_count) { GoodJob::BatchRecord.migrated? ? GoodJob::BatchRecord.count : 0 }
    fetch(:cron_entries_count) { GoodJob::CronEntry.all.size }
    fetch(:processes_count) { GoodJob::Process.active.count }
  end

  class States < ViewGraph
    STATES = %w[scheduled retried queued running succeeded discarded].freeze
    STATES.each { |state| fetch(state.to_sym) { |scope:| scope.public_send(state).count } }

    def counts
      STATES.index_with { |state| public_send(state) }
    end
  end

  class Rows < ViewGraph
    fetch(:records) { |scope:| scope.to_a }
  end
end
