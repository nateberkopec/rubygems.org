# frozen_string_literal: true

module MaintenanceTaskPages
  def index
    @available_tasks = MaintenancePage::Index.start.tasks
  end

  def show
    arguments = params.except(:id, :controller, :action).permit!
    task = MaintenanceTasks::TaskDataShow.new(params.fetch(:id), runs_cursor: params[:cursor], arguments:)
    @task = MaintenancePage::Detail.start(task:)
    MaintenanceTasks::Task.named(task.name) if @task.active_runs.empty? && @task.runs_page.records.empty?
  end

  module RunForm
    def render_to_body(...)
      @task = MaintenancePage::Detail.start(task: @task) if @task.is_a?(MaintenanceTasks::TaskDataShow)
      super
    end
  end
end
