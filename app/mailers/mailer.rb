# frozen_string_literal: true

class Mailer < ApplicationMailer
  # target_email is captured at enqueue time. Jobs enqueued before it existed
  # carry no target and are skipped rather than issuing a token for the
  # user's current (possibly changed) address.
  def email_reset(user, target_email = nil, token: nil)
    confirmation_mail(user, target_email, token)
  end

  def email_reset_update(user)
    @user = user
    mail to: @user.email,
         subject: I18n.t("mailer.email_reset_update.subject", host: Gemcutter::HOST_DISPLAY)
  end

  def email_confirmation(user, target_email = nil, token: nil)
    confirmation_mail(user, target_email, token)
  end

  def admin_manual(user, subject, body)
    @user = user
    @body = body
    @sub_title = subject
    mail to: @user.email,
         subject: subject do |format|
           format.html
           format.text
         end
  end

  def deletion_complete(email)
    mail to: email,
         subject: I18n.t("mailer.deletion_complete.subject", host: Gemcutter::HOST_DISPLAY)
  end

  def deletion_failed(email)
    mail to: email,
         subject: I18n.t("mailer.deletion_failed.subject", host: Gemcutter::HOST_DISPLAY)
  end

  def notifiers_changed(user_id)
    @page = MailPage::Notifications.start(user_id:)
    @user = @page.user

    mail to: @user.email,
         subject: I18n.t("mailer.notifiers_changed.subject", host: Gemcutter::HOST_DISPLAY,
           default: "You changed your RubyGems.org email notification settings")
  end

  def gem_pushed(pushed_by, version_id, notified_user_id)
    page = MailPage::Release.start(version_id:, user_id: notified_user_id)
    @version = page.version
    notified_user = page.user
    @pushed_by_user = pushed_by

    mail to: notified_user.email,
      subject: I18n.t("mailer.gem_pushed.subject", gem: @version.to_title, host: Gemcutter::HOST_DISPLAY,
                      default: "Gem %{gem} pushed to RubyGems.org")
  end

  def gem_trusted_publisher_added(rubygem_trusted_publisher, created_by_user, notified_user)
    @page = MailPage::TrustedPublisher.start(publisher: rubygem_trusted_publisher)
    @rubygem_trusted_publisher = rubygem_trusted_publisher
    @created_by_user = created_by_user
    @notified_user = notified_user

    mail to: notified_user.email,
      subject: I18n.t("mailer.gem_trusted_publisher_added.subject",
        gem: @page.rubygem.name,
        host: Gemcutter::HOST_DISPLAY,
        default: "Trusted publisher added to %{gem} on RubyGems.org")
  end

  def webauthn_credential_created(webauthn_credential_id)
    @webauthn_credential = MailPage::Credential.start(id: webauthn_credential_id).credential

    mail to: @webauthn_credential.user.email,
      subject: I18n.t("mailer.webauthn_credential_created.subject", host: Gemcutter::HOST_DISPLAY)
  end

  def webauthn_credential_removed(user_id, nickname, deleted_at)
    @user = MailPage::Recipient.start(user_id:).user
    @nickname = nickname
    @deleted_at = deleted_at

    mail to: @user.email,
      subject: I18n.t("mailer.webauthn_credential_removed.subject", host: Gemcutter::HOST_DISPLAY)
  end

  def totp_enabled(user_id, enabled_at)
    @user = MailPage::Recipient.start(user_id:).user
    @enabled_at = enabled_at

    mail to: @user.email,
      subject: I18n.t("mailer.totp_enabled.subject", host: Gemcutter::HOST_DISPLAY)
  end

  def totp_disabled(user_id, disabled_at)
    @user = MailPage::Recipient.start(user_id:).user
    @disabled_at = disabled_at

    mail to: @user.email,
      subject: I18n.t("mailer.totp_disabled.subject", host: Gemcutter::HOST_DISPLAY)
  end

  def gem_yanked(yanked_by_user_id, version_id, notified_user_id)
    page = MailPage::Yank.start(version_id:, user_id: notified_user_id, actor_id: yanked_by_user_id)
    @version = page.version
    notified_user = page.user
    @yanked_by_user = page.actor

    mail to: notified_user.email,
         subject: I18n.t("mailer.gem_yanked.subject", gem: @version.to_title, host: Gemcutter::HOST_DISPLAY)
  end

  def reset_api_key(user, template_name)
    @user = user
    mail to: @user.email,
         subject: I18n.t("mailer.reset_api_key.subject", host: Gemcutter::HOST_DISPLAY),
         template_name: template_name
  end

  def api_key_created(api_key_id)
    @api_key = MailPage::Key.start(key_id: api_key_id).key

    mail to: @api_key.user.email,
      subject: I18n.t("mail.api_key_created.subject", default: "New API key created for rubygems.org")
  end

  def api_key_revoked(user_id, api_key_name, enabled_scopes, commit_url)
    @commit_url = commit_url
    @user = MailPage::Recipient.start(user_id:).user
    @api_key_name = api_key_name
    @enabled_scopes = enabled_scopes
    mail to: @user.email,
      subject: I18n.t("mail.api_key_revoked.subject", default: "One of your API keys was revoked on rubygems.org")
  end

  private

  # Shared by email_reset and email_confirmation; each renders its own
  # template via action_name.
  def confirmation_mail(user, target_email, token)
    @user = user
    @token = token || (target_email && user.issue_email_confirmation!(target_email))
    return log_skipped_confirmation unless @token

    mail to: target_email,
         subject: I18n.t("mailer.confirmation_subject", host: Gemcutter::HOST_DISPLAY,
         default: "Please confirm your email address with #{Gemcutter::HOST_DISPLAY}") do |format|
           format.html
           format.text
         end
  end

  def log_skipped_confirmation
    Rails.logger.info("[mailer:#{action_name}] confirmation target missing or changed. skipping sending mail for #{@user.handle}")
  end
end
