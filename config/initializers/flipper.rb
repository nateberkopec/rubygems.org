# frozen_string_literal: true

require "flipper/adapters/active_record"

Flipper.configure do |config|
  config.adapter { Flipper::Adapters::ActiveRecord.new }
end

Flipper::UI.configure do |ui_config|
  ui_config.banner_text = "#{Rails.env.capitalize} Environment"

  ui_config.add_actor_placeholder = "Enter user:handle OR org:handle"
  ui_config.actor_names_source = ->(keys) { FeatureFlagPage::Actors.start(keys:).labels }
end

Rails.configuration.to_prepare do
  Flipper::UI::Action.prepend FeatureFlagRendering
  Flipper::UI::Actions::Features.prepend FeatureFlagRendering::List
  Flipper::UI::Actions::Settings.prepend FeatureFlagRendering::Settings
  [Flipper::UI::Actions::Feature, Flipper::UI::Actions::ActorsGate, Flipper::UI::Actions::GroupsGate].each do |action|
    action.prepend FeatureFlagRendering::Detail
  end
end
