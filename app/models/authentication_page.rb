# frozen_string_literal: true

module AuthenticationPage
  Challenge = Data.define(:url, :options)
  Verification = Data.define(:challenge)
  SecondFactor = Data.define(:challenge, :otp_url, :totp, :recovery)
  CliPrompt = Data.define(:challenge, :name)
  Failure = Data.define(:message)
  Recovery = Data.define(:codes, :continue_path)
  Totp = Data.define(:account, :seed, :qr)
  Registration = Data.define(:form, :enabled)
  PasswordReset = Data.define(:errors, :compromised)
  Confirmation = Data.define(:email, :confirmed, :binding_id)

  class Compromised < ViewGraph
    input :email
    fetch(:mfa) { |user:, **| user.mfa_enabled? }
  end

  class SignIn < ViewGraph
    input :challenge
    fetch(:development_users) { User.order(:id).pluck(:id, :handle).freeze } if Gemcutter::ENABLE_DEVELOPMENT_LOG_IN
  end
end
