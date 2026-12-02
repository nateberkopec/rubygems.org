# frozen_string_literal: true

module MaintenancePage
  class Index < ViewGraph
    fetch(:tasks) { MaintenanceTasks::TaskDataIndex.available_tasks.group_by(&:category) }
  end

  class Detail < ViewGraph
    input :task
    delegate :to_s, :deleted?, :parameter_names, :csv_task?, :new, to: :task

    fetch(:active_runs) { |task:| task.active_runs.to_a }
    fetch(:runs_page) { |task:| task.runs_page.tap(&:records) }
    fetch(:code) { |task:| task.code }

    def refresh?
      active_runs.any?
    end
  end
end
