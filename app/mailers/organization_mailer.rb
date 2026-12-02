# frozen_string_literal: true

class OrganizationMailer < ApplicationMailer
  def user_invited(membership)
    page = MailPage::Invitation.start(membership:)
    @user = page.user
    @invited_by = page.inviter
    @organization = page.organization
    @accept_url = organization_invitation_url(@organization, host: Gemcutter::HOST)

    mail(to: @user.email, subject: "You've been invited to join #{@organization.handle}")
  end
end
