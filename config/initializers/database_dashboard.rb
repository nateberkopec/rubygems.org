# frozen_string_literal: true

Rails.autoloaders.main.on_load("PgHero::HomeController") do |controller|
  controller.include ViewGraph::Rendering
  controller.prepend DatabaseDashboardRendering
end
