# frozen_string_literal: true

module FeatureFlagPage
  class List < ViewGraph
    fetch :reader do |adapter:|
      FeatureFlagPage.reader(adapter).tap(&:preload_all)
    end
  end

  class Detail < ViewGraph
    fetch(:reader) { |adapter:, name:| FeatureFlagPage.reader(adapter).tap { |dsl| dsl.preload([name]) } }
  end

  class Settings < ViewGraph
    fetch(:reader) { |adapter:| FeatureFlagPage.reader(adapter).tap(&:features) }
  end

  class Actors < ViewGraph
    input :keys
    fetch(:users) { |keys:| names(User, "user", keys) }
    fetch(:organizations) { |keys:| names(Organization, "org", keys) }

    def self.names(model, prefix, keys)
      handles = keys.filter_map { |key| key.split(":")[1] if key.start_with?("#{prefix}:") }
      model.where(handle: handles).pluck(:handle).index_with { |handle| "#{handle} (#{model.name})" }
    end

    def labels
      keys.index_with do |key|
        type, handle = key.split(":")
        label = case type
                when "user" then users[handle]
                when "org" then organizations[handle]
                end
        label || "#{key} (invalid)"
      end
    end
  end

  def self.reader(adapter)
    Flipper.new(adapter).tap { |dsl| dsl.memoize = true }
  end
end
