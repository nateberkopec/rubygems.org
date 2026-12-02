# frozen_string_literal: true

class Rubygems::Transfer::UsersController < Rubygems::Transfer::BaseController
  layout "onboarding"

  def edit
    authorize @rubygem_transfer.organization, :add_gem?
    render_transfer GemTransferPage::Users
  end

  def update
    authorize @rubygem_transfer.organization, :add_gem?

    if @rubygem_transfer.update(rubygem_transfer_params)
      redirect_to confirm_transfer_rubygems_path
    else
      render_transfer GemTransferPage::Users, template: :edit, status: :unprocessable_content
    end
  end

  private

  def rubygem_transfer_params
    params.fetch(:rubygem_transfer, {}).permit(invites_attributes: [%i[id role]])
  end
end
