# frozen_string_literal: true

class Organizations::Onboarding::BaseController < ApplicationController
  before_action :redirect_to_signin, unless: :signed_in?
  before_action :redirect_to_new_mfa, if: :mfa_required_not_yet_enabled?
  before_action :render_not_found, unless: :organizations_enabled?
  before_action :find_or_initialize_onboarding
  before_action :set_breadcrumbs

  layout "onboarding"

  def find_or_initialize_onboarding
    @organization_onboarding = OrganizationOnboarding
      .where.not(status: :completed)
      .find_or_initialize_by(created_by: Current.user)
  end

  def set_breadcrumbs
    add_breadcrumb t("breadcrumbs.dashboard"), dashboard_path
    add_breadcrumb "Create Org"
  end

  private

  def render_onboarding(graph = OnboardingPage, template: action_name, status: :ok)
    render_page graph.start(form: @organization_onboarding, creator: current_user), template:, status:
  end

  def organizations_enabled?
    FeatureFlag.enabled?(FeatureFlag::ORGANIZATIONS, current_user)
  end
end
