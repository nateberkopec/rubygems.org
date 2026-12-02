# frozen_string_literal: true

class Rubygems::Transfer::RubygemsController < Rubygems::Transfer::BaseController
  layout "onboarding"

  def edit
    render_transfer GemTransferPage::Gems
  end

  def update
    if @rubygem_transfer.update(rubygem_transfer_params)
      redirect_to users_transfer_rubygems_path
    else
      render_transfer GemTransferPage::Gems, template: :edit, status: :unprocessable_content
    end
  end

  private

  def rubygem_transfer_params
    params.permit(rubygem_transfer: { rubygems: [] }).fetch(:rubygem_transfer, {})
  end
end
