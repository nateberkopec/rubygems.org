# frozen_string_literal: true

class ApiKeysPage < AccountPage
  input :issued_key, :expired

  fetch(:expired_keys?) { |user:, **| user.api_keys.not_oidc.expired.exists? }
  fetch(:roles?) { |user:, **| user.oidc_api_key_roles.exists? }
  fetch :keys do |user:, expired:, number:, **|
    keys = user.api_keys.not_oidc
    scope = expired ? keys.expired.order(expires_at: :desc, id: :desc) : keys.unexpired
    PageSlice.from(scope.preload(ownership: :rubygem).strict_loading.readonly.page(number))
  end

  class Form < AccountPage::Form
    GemOption = Data.define(:id, :name)

    fetch(:selected_gem_id) { |form:, **| form.rubygem_id }
    fetch(:gems) { |user:, **| user.rubygems.by_name.pluck(:id, :name).map { |attrs| GemOption.new(*attrs) }.freeze }
  end
end
