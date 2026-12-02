# frozen_string_literal: true

if Rails.env.local?
  %w[ViewComponentsController Turbo::Native::NavigationController].each do |name|
    Rails.autoloaders.main.on_load(name) { |controller| controller.include ViewGraph::Rendering }
  end
end

if Rails.env.test?
  Rails.autoloaders.main.on_load("ViewComponentsSystemTestController") do |controller|
    controller.include ViewGraph::Rendering
    controller.prepend SystemTestFixtureRendering
  end
end

if Rails.env.development?
  Rails.configuration.to_prepare do
    Lookbook::PreviewEntity.prepend ComponentPreviewRendering::Arguments
    Lookbook::ApplicationController.include ViewGraph::Rendering
    [Lookbook::InspectorController, Lookbook::PreviewsController, Lookbook::EmbedsController].each do |controller|
      controller.include ComponentPreviewRendering
    end
  end

  Rails.autoloaders.main.on_load("LetterOpenerWeb::LettersController") do |controller|
    controller.include ViewGraph::Rendering
    controller.prepend LetterInboxRendering
  end
end
