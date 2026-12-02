# frozen_string_literal: true

class WebHooksMailer < ApplicationMailer
  def webhook_deleted(user_id, rubygem_id, url, failure_count)
    page = MailPage::DeletedHook.start(user_id:, rubygem_id:)
    @user = page.user
    @rubygem = page.rubygem
    @url = url
    @failure_count = failure_count

    mail to: @user.email,
         subject: t("mailer.web_hook_deleted.subject", host: Gemcutter::HOST_DISPLAY) do |format|
           format.html
           format.text
         end
  end

  def webhook_disabled(web_hook)
    page = MailPage::DisabledHook.start(hook: web_hook)
    @user = page.user
    @rubygem = page.rubygem
    @web_hook = web_hook
    @delete_command = "gem install gemcutter && gem webhook#{" #{@rubygem.name}" unless web_hook.global?} --remove '#{web_hook.url}'"

    mail to: @user.email,
         subject: t("mailer.web_hook_disabled.subject", host: Gemcutter::HOST_DISPLAY) do |format|
           format.html
           format.text
         end
  end
end
