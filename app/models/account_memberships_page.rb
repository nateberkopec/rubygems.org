# frozen_string_literal: true

class AccountMembershipsPage < ViewGraph
  MembershipRow = Data.define(:name, :handle, :role)

  fetch :memberships do |user:, **|
    user.memberships.joins(:organization).pluck("organizations.name", "organizations.handle", :role)
      .map { |attributes| MembershipRow.new(*attributes) }.freeze
  end

  fetch(:organizations_enabled?) { |user:, **| FeatureFlag.enabled?(FeatureFlag::ORGANIZATIONS, user) }
end
