# frozen_string_literal: true

class OIDC::ApiKeyRolePage < AccountPage::Detail
  fetch :tokens do |record:, **|
    PageSlice.from(record.id_tokens.order(id: :desc).preload(:api_key, :api_key_role).page(1).per(10).strict_loading.readonly)
  end

  class FormChoices < AccountPage
    fetch(:providers) { OIDC::Provider.select(:id, :issuer).readonly.to_a.freeze }
    fetch(:gems) { |user:, **| user.rubygems.by_name.pluck(:name).freeze }
  end

  class Form < FormChoices
    input :form
    fetch(:claims) { |form:, **| form.provider&.configuration&.claims_supported }
  end

  class NewForm < FormChoices
    fetch(:rubygem) { |gem_name:, **| Rubygem.find_by(name: gem_name) if gem_name.present? }
    fetch(:github, after: :rubygem) { |gem, **| gem&.links&.github }
    fetch(:provider, after: :github) { |uri, **| OIDC::Provider.github_actions if uri }
    fetch(:claims, after: :provider) { |provider, **| provider&.configuration&.claims_supported }
    fetch :role_name, after: :rubygem do |gem, user:, **|
      next unless gem
      base = "Push #{gem.name}"
      count = user.oidc_api_key_roles.where("name ILIKE ?", "#{base}%").count
      count.positive? ? "#{base} #{count + 1}" : base
    end
    fetch :form, after: %i[rubygem github provider role_name] do |gem, uri, provider, name, **inputs|
      repository = uri ? uri.path.split("/")[1, 2].join("/") : ""
      conditions = [
        OIDC::AccessPolicy::Statement::Condition.new(claim: "aud", operator: "string_equals", value: Gemcutter::HOST),
        OIDC::AccessPolicy::Statement::Condition.new(claim: "repository", operator: "string_equals", value: repository)
      ]
      policy = OIDC::AccessPolicy.new(statements: [OIDC::AccessPolicy::Statement.new(conditions:)])
      permissions = OIDC::ApiKeyPermissions.new(gems: [gem&.name].compact, scopes: inputs.fetch(:scopes))
      OIDC::ApiKeyRole.new(user: inputs.fetch(:user), provider:, name:, access_policy: policy, api_key_permissions: permissions)
    end
  end
end
