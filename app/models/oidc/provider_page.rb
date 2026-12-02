# frozen_string_literal: true

class OIDC::ProviderPage < ViewGraph
  fetch(:member?) { |user:, **| user.memberships.exists? }

  class Index < self
    Provider = Data.define(:id, :issuer)

    fetch :providers do |number:, **|
      PageSlice.from(OIDC::Provider.page(number)) { |provider| Provider.new(provider.id, provider.issuer) }
    end
  end

  class Show < self
    input :provider
    Role = Data.define(:name, :token, :provider)

    fetch :roles do |user:, provider:|
      PageSlice.from(user.oidc_api_key_roles.where(provider:).page(1).per(10)) { |role| Role.new(role.name, role.token, provider) }
    end
  end
end
