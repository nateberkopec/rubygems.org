# frozen_string_literal: true

class Rubygems::Transfer::OrganizationsController < Rubygems::Transfer::BaseController
  rescue_from ActiveRecord::RecordNotFound, with: -> { redirect_to dashboard_path }

  layout "onboarding"

  def new
    render_transfer GemTransferPage::Organizations
  end

  def create
    @organization = current_user.organizations.find_by(handle: organization_params[:rubygem_transfer][:organization])

    @rubygem_transfer.organization = @organization
    if @rubygem_transfer.save
      redirect_to rubygems_transfer_rubygems_path
    else
      render_transfer GemTransferPage::Organizations, template: :new, status: :unprocessable_content
    end
  end

  private

  def organization_params
    params.permit(rubygem_transfer: [:organization])
  end
end
