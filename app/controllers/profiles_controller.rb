# frozen_string_literal: true

class ProfilesController < ApplicationController
  include EmailResettable
  include GemSortable

  before_action :redirect_to_signin, unless: :signed_in?, except: :show
  before_action :set_gem_sort, only: :show
  before_action :set_page, only: :show
  before_action :redirect_to_new_mfa, if: :mfa_required_not_yet_enabled?, except: :show
  before_action :redirect_to_settings_strong_mfa_required, if: :mfa_required_weak_level_enabled?, except: :show
  before_action :verify_password, only: %i[update destroy]
  before_action :disable_cache, only: :edit

  layout "subject", only: %i[show edit update]

  def show
    user = User.confirmed.find_by_slug!(params[:id])
    return render_not_found unless user

    scope = user.rubygems.with_versions.name_matches(params[:gem_filter]).sorted_by(@gem_sort)
      .page(@page).preload(:most_recent_version, :gem_download).strict_loading
    add_breadcrumb user.display_handle
    render_page ProfilePage.start(user:, profile: ProfilePage.header(user, current_user), scope:, sort: @gem_sort, sort_options: @gem_sort_options)
  end

  def me
    redirect_to profile_path(current_user.display_id)
  end

  def edit
    add_breadcrumb(current_user.handle)
    render_page ProfileEditPage.start(user: current_user, form: current_user)
  end

  def update
    form = current_user.clone
    if form.update(params_user)
      if form.saved_change_to_unconfirmed_email?
        email_reset(current_user)
        flash[:notice] = t(".confirmation_mail_sent")
      else
        flash[:notice] = t(".updated")
      end
      redirect_to edit_profile_path
    else
      current_user.reload
      render_page ProfileEditPage.start(user: current_user, form:), template: :edit
    end
  end

  def delete
    render_page ProfileDeletionPage.start(user: current_user)
  end

  def destroy
    DeleteUserJob.perform_later(user: current_user, actor: current_user)
    sign_out
    redirect_to root_path, notice: t(".request_queued")
  end

  def security_events
    @security_events = current_user.events.order(id: :desc).page(params[:page]).per(50)
    render Profiles::SecurityEventsView.new(security_events: @security_events)
  end

  private

  def params_user
    params.expect(user: PERMITTED_PROFILE_PARAMS).tap do |hash|
      hash.delete(:unconfirmed_email) if hash[:unconfirmed_email] == current_user.email
    end
  end

  PERMITTED_PROFILE_PARAMS = %i[handle twitter_username unconfirmed_email public_email full_name].freeze

  def verify_password
    password = params.expect(user: :password)[:password]
    return if current_user.authenticated?(password)
    redirect_to edit_profile_path, notice: t("profiles.request_denied")
  end
end
