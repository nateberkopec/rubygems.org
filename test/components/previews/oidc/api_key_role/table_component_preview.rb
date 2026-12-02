# frozen_string_literal: true

class OIDC::ApiKeyRole::TableComponentPreview < Lookbook::Preview
  def default(api_key_roles: OIDC::ApiKeyRole.preload(:provider).limit(3).strict_loading.to_a)
    render OIDC::ApiKeyRole::TableComponent.new(
      api_key_roles:
    )
  end
end
