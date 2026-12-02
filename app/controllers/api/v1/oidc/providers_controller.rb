# frozen_string_literal: true

class Api::V1::OIDC::ProvidersController < Api::BaseController
  before_action :deny_shared_cache
  before_action :authenticate_with_api_key
  before_action :verify_user_api_key

  def index
    render_json_payload ApiPayloadPage::Collection.start(scope: OIDC::Provider.all)
  end

  def show
    render_json_payload ApiPayloadPage::Lookup.start(scope: OIDC::Provider.all, id: params.expect(:id))
  end
end
