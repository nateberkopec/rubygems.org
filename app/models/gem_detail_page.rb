# frozen_string_literal: true

class GemDetailPage < GemSidebar::Full
  fetch(:versions) { |rubygem:, version:, locked:, **| rubygem.public_versions_with_extra_version(locked ? version : nil).freeze }
  fetch(:advisories) { |rubygem:, **| rubygem.advisories.visible.readonly.to_a.freeze }
  fetch(:navigation) { |version:, **| version&.previous_and_next_in_display_order }
  fetch(:dependencies?) { |version:, **| version&.indexed? && version.dependencies.exists? }
  fetch(:bundler) { |version:, locked:, **| version.to_bundler(locked_version: locked) if version&.indexed? }
  fetch(:install) { |version:, **| version.to_install if version&.indexed? }
  fetch(:show_all?, after: :version_count) { |count, rubygem:, **| show_all_versions?(rubygem, count) }
  fetch(:pushable?, after: :versions) { |versions, rubygem:, **| rubygem.pushable? if versions.empty? }
  fetch(:pusher) { |version:, **| version&.pusher }
  fetch(:publisher, after: :pusher) { |pusher, version:, **| version&.pusher_api_key&.owner unless pusher }
  fetch(:yanker) { |version:, **| version&.yanker }
  fetch(:attestations) { |version:, **| version.attestations.readonly.to_a.freeze if version }

  def self.show_all_versions?(rubygem, count)
    count > 5 || rubygem.yanked_versions?
  end
end
