# frozen_string_literal: true

if Rails.env.development?
  Rails.autoloaders.main.on_load("LetterOpenerWeb::LettersController") do |controller|
    controller.include ViewGraph::Rendering
    controller.prepend LetterInboxRendering
  end
end
