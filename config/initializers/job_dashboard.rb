# frozen_string_literal: true

%w[Batches CronEntries Frontends Jobs Metrics Processes Performances].each do |name|
  Rails.autoloaders.main.on_load("GoodJob::#{name}Controller") do |controller|
    controller.include ViewGraph::Rendering
    controller.prepend JobDashboardRendering.const_get(name, false)
  end
end
