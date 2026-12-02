# frozen_string_literal: true

class SubscriptionsPage < AccountPage
  GemRow = Data.define(:name, :slug, :most_recent_version)
  Release = Data.define(:summary, :description)

  fetch(:subscribed_gems) { |user:| rows(user.subscribed_gems.with_versions.by_name) }

  def self.rows(scope)
    scope.preload(:most_recent_version).strict_loading.map do |gem|
      version = gem.most_recent_version
      GemRow.new(gem.name, gem.slug, Release.new(version.summary, version.description))
    end.freeze
  end
end
