# frozen_string_literal: true

class ApiKeysController < ApplicationController
  before_action :disable_cache, only: :index
  before_action :set_page, only: :index

  layout "subject", only: %i[index new edit create update]

  include ApiKeyable
  include SessionVerifiable

  verify_session_before

  def index
    page = ApiKeysPage.start(user: current_user, issued_key: session.delete(:api_key), expired: params[:expired] == "true", number: @page)
    return redirect_to new_profile_api_key_path if !page.expired && page.keys.empty? && !page.expired_keys?
    render_page page
  end

  def new
    @api_key = current_user.api_keys.build
    render_form :new
  end

  def edit
    @api_key = current_user.api_keys.find(params.expect(:id))
    error = if @api_key.soft_deleted?
              t(".invalid_key")
            elsif @api_key.expired?
              t(".expired_key")
            end
    return render_form(:edit) if error.blank?

    flash[:error] = error
    redirect_to profile_api_keys_path
  end

  def create
    key = generate_unique_rubygems_key
    build_params = { owner: current_user, hashed_key: hashed_key(key), **api_key_create_params }
    @api_key = ApiKey.new(build_params)

    if @api_key.errors.present?
      flash.now[:error] = @api_key.errors.full_messages.to_sentence
      @api_key = current_user.api_keys.build(api_key_create_params.merge(rubygem_id: nil))
      return render_form :new
    end

    if @api_key.save
      Mailer.api_key_created(@api_key.id).deliver_later

      session[:api_key] = key
      redirect_to profile_api_keys_path, flash: { notice: t(".success") }
    else
      flash.now[:error] = @api_key.errors.full_messages.to_sentence
      render_form :new
    end
  end

  def update
    @api_key = current_user.api_keys.find(params.expect(:id))
    @api_key.assign_attributes(api_key_update_params(@api_key))

    if @api_key.errors.present?
      flash.now[:error] = @api_key.errors.full_messages.to_sentence
      return render_form :edit
    end

    if @api_key.save
      redirect_to profile_api_keys_path, flash: { notice: t(".success") }
    else
      flash.now[:error] = @api_key.errors.full_messages.to_sentence
      render_form :edit
    end
  end

  def destroy
    api_key = current_user.api_keys.find(params.expect(:id))

    if api_key.expired?
      flash[:error] = t(".already_expired")
    elsif api_key.expire!
      flash[:notice] = t(".success", name: api_key.name)
    else
      flash[:error] = api_key.errors.full_messages.to_sentence
    end
    redirect_to profile_api_keys_path
  end

  def reset
    if current_user.api_keys.expire_all!
      flash[:notice] = t(".success")
    else
      flash[:error] = t("try_again")
    end
    redirect_to profile_api_keys_path
  end

  private

  def render_form(template)
    render_page ApiKeysPage::Form.start(user: current_user, form: @api_key), template:
  end

  def verify_session_redirect_path
    case action_name
    when "reset", "destroy"
      profile_api_keys_path
    when "create"
      new_profile_api_key_path
    when "update"
      edit_profile_api_key_path(params[:id])
    else
      super
    end
  end

  def api_key_create_params
    ApiKeysHelper.api_key_params(params.expect(api_key: [:name, *ApiKey::API_SCOPES, :mfa, :rubygem_id, :expires_at]))
  end

  def api_key_update_params(existing_api_key = nil)
    ApiKeysHelper.api_key_params(
      params.expect(api_key: [*ApiKey::API_SCOPES, :mfa, :rubygem_id, scopes: ApiKey::API_SCOPES]), existing_api_key
    )
  end
end
