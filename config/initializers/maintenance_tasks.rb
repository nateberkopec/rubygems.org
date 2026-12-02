# frozen_string_literal: true

MaintenanceTasks.job = "ApplicationMaintenanceTaskJob"

Rails.autoloaders.main.on_load("MaintenanceTasks::ApplicationController") do
  MaintenanceTasks::ApplicationController.include ViewGraph::Rendering
  MaintenanceTasks::ApplicationController.include GitHubOAuthable
  MaintenanceTasks::ApplicationController.prepend MaintenanceTasksAuditable
end

Rails.autoloaders.main.on_load("MaintenanceTasks::TasksController") { |controller| controller.prepend MaintenanceTaskPages }
Rails.autoloaders.main.on_load("MaintenanceTasks::RunsController") { |controller| controller.prepend MaintenanceTaskPages::RunForm }
