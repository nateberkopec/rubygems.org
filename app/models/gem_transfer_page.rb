# frozen_string_literal: true

class GemTransferPage < ViewGraph
  input :transfer
  fetch(:handle) { |transfer:, **| transfer.organization&.handle }
  fetch(:selected_names) { |transfer:, **| transfer.selected_rubygems.pluck(:name).freeze }
  fetch(:invites) { |transfer:, **| transfer.reviewable_invites.freeze }
  fetch(:approved, after: :invites) { |invites, **| invites.select { |invite| invite.role.present? }.freeze }

  class Organizations < self
    fetch(:options) { |user:, **| user.organizations.pluck(:name, :handle).freeze }
  end

  class Gems < self
    fetch(:available) { |transfer:, **| transfer.available_rubygems.readonly.to_a.freeze }
  end

  class Users < self
    fetch :roles, after: :invites do |invites, transfer:, user:|
      next if invites.empty?
      membership = Membership.new(organization: transfer.organization, role: :owner)
      roles = OrganizationInvite.roles
      roles = roles.except("owner") unless Pundit.policy!(user, membership).create?
      roles.map { |role, _| [Membership.human_attribute_name("role.#{role}"), role] }.freeze
    end
  end
end
