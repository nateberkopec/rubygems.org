# frozen_string_literal: true

class DashboardPage < AccountMembershipsPage
  Pusher = Data.define(:id, :display_id, :display_handle)
  Update = Data.define(:authored_at, :number, :name, :slug, :pusher, :publisher)

  fetch :my_gems do |user:|
    user.rubygems.with_versions.by_downloads.preload(:most_recent_version, :gem_download).strict_loading.map { |gem| GemSummary.from(gem) }.freeze
  end

  fetch(:subscribed_gems_count) { |user:| user.subscribed_gems.with_versions.count }
  fetch(:subscribed_gems) { |user:| SubscriptionsPage.rows(user.subscribed_gems.with_versions.limit(5)) }

  fetch :latest_updates do |user:|
    Version.subscribed_to_by(user).published.limit(Gemcutter::DEFAULT_PAGINATION)
      .preload(:rubygem, :pusher, pusher_api_key: :owner).strict_loading.map do |version|
        pusher = version.pusher
        actor = Pusher.new(pusher.id, pusher.display_id, pusher.display_handle) if pusher
        owner = version.pusher_api_key&.owner unless pusher
        raise ArgumentError, "unknown api_key_owner type #{owner.class}" if owner && !owner.is_a?(OIDC::TrustedPublisher::GitHubAction)
        Update.new(version.authored_at, version.number, version.rubygem.name, version.rubygem.slug, actor, owner&.name)
      end.freeze
  end
end
