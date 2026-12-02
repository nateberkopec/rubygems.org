# frozen_string_literal: true

class AccountPage < ViewGraph
  input :user
  fetch(:member?) { |user:, **| user.memberships.exists? }
end
