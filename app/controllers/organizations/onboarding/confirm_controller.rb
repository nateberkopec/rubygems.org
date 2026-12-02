# frozen_string_literal: true

class Organizations::Onboarding::ConfirmController < Organizations::Onboarding::BaseController
  def edit
    render_onboarding
  end

  def update
    @organization_onboarding.onboard!

    flash[:notice] = I18n.t("organization_onboardings.confirm.success")
    redirect_to organization_path(@organization_onboarding.organization)
  rescue ActiveRecord::ActiveRecordError
    flash.now[:error] = "Onboarding error: #{@organization_onboarding.error}"
    render_onboarding template: :edit, status: :unprocessable_content
  end
end
