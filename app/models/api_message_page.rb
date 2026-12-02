# frozen_string_literal: true

class ApiMessagePage < ViewGraph
  input :message
  fetch :warning do |api_key:, **|
    if api_key&.mfa_recommended_not_yet_enabled?
      "multifactor_auths.api.mfa_recommended_not_yet_enabled"
    elsif api_key&.mfa_recommended_weak_level_enabled?
      "multifactor_auths.api.mfa_recommended_weak_level_enabled"
    end
  end
end
