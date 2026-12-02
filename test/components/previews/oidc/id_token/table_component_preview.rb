# frozen_string_literal: true

class OIDC::IdToken::TableComponentPreview < Lookbook::Preview
  def default(id_tokens: OIDC::IdToken.preload(:api_key, :api_key_role).limit(3).strict_loading.to_a)
    render OIDC::IdToken::TableComponent.new(
      id_tokens:
    )
  end
end
