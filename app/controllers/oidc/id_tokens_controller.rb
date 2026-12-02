# frozen_string_literal: true

class OIDC::IdTokensController < ApplicationController
  include ApiKeyable

  include SessionVerifiable

  verify_session_before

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
    scope = current_user.oidc_id_tokens.preload(:api_key, :api_key_role, :provider)
    page = AccountPage::Lookup.start(user: current_user, scope:, id: params.expect(:id))
    add_breadcrumb(page.record.jti)

    render_page page, view: OIDC::IdTokens::ShowView
  end
end
