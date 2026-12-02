# frozen_string_literal: true

module MailPage
  class Notifications < ViewGraph
    include NotificationRows
  end

  class TrustedPublisher < ViewGraph
    fetch(:rubygem) { |publisher:| publisher.rubygem }
    fetch(:publisher_name) { |publisher:| publisher.trusted_publisher.name }
  end

  class Key < ViewGraph
    fetch(:role) { |key:| key.oidc_api_key_role }
  end

  class Confirmation < ViewGraph
    fetch(:authorizer) { |ownership:| ownership.authorizer.display_handle }
  end
end
