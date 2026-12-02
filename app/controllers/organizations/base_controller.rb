# frozen_string_literal: true

class Organizations::BaseController < ApplicationController
  before_action :redirect_to_signin, unless: :signed_in?
  before_action :redirect_to_new_mfa, if: :mfa_required_not_yet_enabled?
  before_action :redirect_to_settings_strong_mfa_required, if: :mfa_required_weak_level_enabled?
  before_action :find_organization

  layout "subject"

  private

  def render_organization(graph = OrganizationPage, template: action_name, status: :ok, **inputs)
    page = graph.start(organization: @organization, policy: policy(@organization), user: current_user, **inputs)
    render_page page, template:, status:
  end

  def find_organization
    @organization = Organization.find_by_handle!(params[:organization_id])
  end
end
