# frozen_string_literal: true

class OIDC::ApiKeyRolePage < AccountPage::Detail
  fetch :tokens do |record:, **|
    PageSlice.from(record.id_tokens.order(id: :desc).preload(:api_key, :api_key_role).page(1).per(10).strict_loading.readonly)
  end

  class Form < AccountPage::Form
    fetch(:providers) { OIDC::Provider.select(:id, :issuer).readonly.to_a.freeze }
    fetch(:gems) { |user:, **| user.rubygems.by_name.pluck(:name).freeze }
    fetch(:claims) { |form:, **| form.provider&.configuration&.claims_supported }
  end
end
