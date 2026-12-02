# frozen_string_literal: true

class ProfileDeletionPage < ViewGraph
  input :user
  fetch(:sole) { |user:| display_gems(user.only_owner_gems) }
  fetch(:owned) { |user:| display_gems(user.rubygems_downloaded) }
  fetch(:shared, after: %i[owned sole]) { |owned, sole, **| (owned - sole).freeze }

  def self.display_gems(scope)
    scope.preload(:owners, :latest_version, :gem_download).strict_loading.readonly.to_a.freeze
  end
end
