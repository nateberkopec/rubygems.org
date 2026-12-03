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
    input :can_invite_owner? do |transfer:, user:|
      membership = Membership.new(organization: transfer.organization, role: :owner)
      Pundit.policy!(user, membership).create?
    end

    input(:locale) { |**| I18n.locale }

    fetch :roles, after: %i[invites can_invite_owner? locale], connection: false do |invites, can_invite_owner, locale, **|
      next if invites.empty?
      roles = OrganizationInvite.roles
      roles = roles.except("owner") unless can_invite_owner
      roles.map { |role, _| [Membership.human_attribute_name("role.#{role}", locale:), role] }.freeze
    end
  end
end
