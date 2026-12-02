# frozen_string_literal: true

class OIDC::ProviderPage < AccountPage
  class Index < self
    Provider = Data.define(:id, :issuer)

    fetch :providers do |number:, **|
      PageSlice.from(OIDC::Provider.page(number)) { |provider| Provider.new(provider.id, provider.issuer) }
    end
  end

  class Show < self
    fetch(:provider) { |id:, **| OIDC::Provider.find(id) }
    Role = Data.define(:name, :token, :provider)

    fetch :roles, after: :provider do |provider, user:, **|
      PageSlice.from(user.oidc_api_key_roles.where(provider:).page(1).per(10)) { |role| Role.new(role.name, role.token, provider) }
    end
  end
end
