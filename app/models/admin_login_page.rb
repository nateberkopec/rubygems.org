# frozen_string_literal: true

class AdminLoginPage < ViewGraph
  fetch(:admins) { Admin::GitHubUser.order(:id).pluck(:id, :login) } if Gemcutter::ENABLE_DEVELOPMENT_LOG_IN
end
