# frozen_string_literal: true

class AccountSettingsPage < AccountPage
  input :credential, :mfa_options
  fetch(:credentials) { |user:, **| user.webauthn_credentials.readonly.to_a.freeze }
  fetch(:roles?) { |user:, **| user.oidc_api_key_roles.exists? }
  fetch(:notifications?) { |user:, **| user.ownerships.exists? || user.memberships.confirmed.exists? }
end
