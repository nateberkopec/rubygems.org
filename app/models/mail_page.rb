# frozen_string_literal: true

module MailPage
  class Recipient < ViewGraph
    fetch(:user) { |user_id:, **| User.find(user_id) }
  end

  class Notifications < Recipient
    include NotificationRows
  end

  class Release < Recipient
    fetch(:version) { |version_id:, **| Version.preload(:rubygem).strict_loading.find(version_id) }
  end

  class Yank < Release
    fetch(:actor) { |actor_id:, **| User.find(actor_id) }
  end

  class OwnershipChange < Recipient
    fetch(:rubygem) { |gem_id:, **| Rubygem.find(gem_id) }
    fetch(:actor) { |actor_id:, **| User.find(actor_id) }
  end

  class AddedOwner < OwnershipChange
    fetch(:owner) { |owner_id:, **| User.find(owner_id) }
  end

  class Invitation < ViewGraph
    fetch(:user) { |membership:| membership.user }
    fetch(:inviter) { |membership:| membership.invited_by }
    fetch(:organization) { |membership:| membership.organization }
  end

  class DeletedHook < Recipient
    fetch(:rubygem) { |rubygem_id:, **| Rubygem.find(rubygem_id) if rubygem_id }
  end

  class DisabledHook < ViewGraph
    fetch(:user) { |hook:| hook.user }
    fetch(:rubygem) { |hook:| hook.rubygem }
  end

  class Credential < ViewGraph
    fetch(:credential) { |id:| WebauthnCredential.preload(:user).strict_loading.find(id) }
  end

  class TrustedPublisher < ViewGraph
    fetch(:rubygem) { |publisher:| publisher.rubygem }
    fetch(:publisher_name) { |publisher:| publisher.trusted_publisher.name }
  end

  class Key < ViewGraph
    fetch(:key) { |key_id:| ApiKey.strict_loading.preload(:owner, :oidc_api_key_role).find(key_id) }
  end

  class OwnershipNotice < ViewGraph
    fetch(:user) { |ownership:| ownership.user }
    fetch(:rubygem) { |ownership:| ownership.rubygem }
  end

  class Confirmation < OwnershipNotice
    fetch(:authorizer) { |ownership:| ownership.authorizer.display_handle }
  end
end
