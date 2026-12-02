# frozen_string_literal: true

class OwnersMailer < ApplicationMailer
  include OwnersHelper

  helper :owners

  def ownership_confirmation(ownership)
    @page = MailPage::Confirmation.start(ownership:)
    @ownership = ownership
    @user = @page.user
    @rubygem = @page.rubygem
    mail to: @user.email,
      subject: t("mailer.ownership_confirmation.subject", gem: @rubygem.name, host: Gemcutter::HOST_DISPLAY) do |format|
        format.html
        format.text
      end
  end

  def owner_updated
    @ownership = params[:ownership]
    page = MailPage::OwnershipNotice.start(ownership: @ownership)
    @user = page.user
    @rubygem = page.rubygem

    mail(
      to: @user.email,
      subject: t("mailer.owner_updated.subject", gem: @rubygem.name, host: Gemcutter::HOST_DISPLAY)
    )
  end

  def owner_removed(user_id, remover_id, gem_id)
    page = MailPage::OwnershipChange.start(user_id:, actor_id: remover_id, gem_id:)
    @user = page.user
    @remover = page.actor
    @rubygem = page.rubygem
    mail to: @user.email,
         subject: t("mailer.owner_removed.subject", gem: @rubygem.name)
  end

  def owner_added(user_id, owner_id, authorizer_id, gem_id)
    page = MailPage::AddedOwner.start(user_id:, owner_id:, actor_id: authorizer_id, gem_id:)
    @user = page.user
    @owner = page.owner
    @authorizer = page.actor
    @rubygem = page.rubygem
    mail to: @user.email,
         subject: t("mailer.owner_added.subject_#{owner_i18n_key(@owner, @user)}", gem: @rubygem.name, owner_handle: @owner.display_handle)
  end
end
