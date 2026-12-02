# frozen_string_literal: true

class GemSidebar < ViewGraph
  input :rubygem, :version

  fetch(:version_count) { |rubygem:, **| rubygem.versions_count }
  fetch(:downloads) { |rubygem:, **| rubygem.downloads }
  fetch(:version_downloads) { |version:, **| version&.downloads_count }
  fetch(:latest?) { |rubygem:, version:, **| rubygem.most_recent_version == version }
  fetch(:requires_mfa?) { |rubygem:, **| rubygem.metadata_mfa_required? }
  fetch(:github) { |rubygem:, version:, **| ApplicationController.helpers.github_params(rubygem) if version }

  class Full < self
    Access = Data.define(:ownerships?, :publishers?, :oidc?, :events?)
    Owner = Data.define(:id, :display_id, :display_handle)
    Role = Data.define(:name, :token)

    input :access do |rubygem:, user:, **|
      policy = Pundit.policy!(user, rubygem)
      Access.new(policy.show_unconfirmed_ownerships?, policy.configure_trusted_publishers?, policy.configure_oidc?, policy.show_events?)
    end

    fetch :roles, after: :access do |access, rubygem:, user:, **|
      next unless access.oidc?
      user.oidc_api_key_roles.for_rubygem(rubygem).pluck(:name, :token).map { |attrs| Role.new(*attrs) }.freeze
    end

    fetch(:subscribed?) { |rubygem:, user:, **| user && rubygem.subscribers.exists?(id: user.id) }
    fetch(:unconfirmed?) { |rubygem:, user:, **| rubygem.unconfirmed_ownership?(user) }
    fetch(:organization) { |rubygem:, **| rubygem.organization }
    fetch(:owners) { |rubygem:, **| owner_rows(rubygem.owners) }
    input(:show_owner_mfa?) { |rubygem:, user:, **| !rubygem.owned_by_organization? && rubygem.owned_by?(user) }
    fetch(:without_mfa, after: :show_owner_mfa?) { |show, rubygem:, **| owner_rows(rubygem.owners.without_mfa) if show }

    fetch :links do |rubygem:, version:, **|
      next unless version
      links = rubygem.links(version)
      links.map { |name, url| [name, url, links.verified?(url)].freeze }.freeze
    end

    def self.owner_rows(scope)
      scope.sort_by(&:id).map { |user| Owner.new(user.id, user.display_id, user.display_handle) }.freeze
    end
  end
end
