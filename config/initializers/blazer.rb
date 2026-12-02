# frozen_string_literal: true

Rails.autoloaders.main.on_load("Blazer::BaseController") do
  Blazer::BaseController.include GitHubOAuthable
end

%w[Queries Dashboards Checks].each do |name|
  Rails.autoloaders.main.on_load("Blazer::#{name}Controller") { |controller| controller.prepend(BlazerRendering.const_get(name, false)) }
end
