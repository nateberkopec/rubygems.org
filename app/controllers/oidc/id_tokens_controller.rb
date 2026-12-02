# frozen_string_literal: true

class OIDC::IdTokensController < ApplicationController
  include ApiKeyable

  include SessionVerifiable

  verify_session_before

  before_action :find_id_token, except: %i[index]
  before_action :set_page, only: :index

  layout "subject"

  def index
    add_breadcrumb(t("breadcrumbs.settings"), edit_settings_path)
    add_breadcrumb(t(".title"))

    scope = current_user.oidc_id_tokens.preload(:api_key, :api_key_role).page(@page)
    render_page AccountPage::Collection.start(user: current_user, scope:), view: OIDC::IdTokens::IndexView
  end

  def show
    add_breadcrumb(t("breadcrumbs.settings"), edit_settings_path)
    add_breadcrumb(t("oidc.id_tokens.index.title"), profile_oidc_id_tokens_path)
    add_breadcrumb(@id_token.jti)

    render_page AccountPage::Detail.start(user: current_user, record: @id_token), view: OIDC::IdTokens::ShowView
  end

  private

  def find_id_token
    @id_token = current_user.oidc_id_tokens.preload(:api_key, :api_key_role, :provider).strict_loading.find(params.expect(:id))
  end
end
