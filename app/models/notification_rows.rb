# frozen_string_literal: true

module NotificationRows
  extend ActiveSupport::Concern

  OwnershipRow = Data.define(:id, :name, :push_notifier?, :owner_notifier?)
  MembershipRow = Data.define(:id, :handle, :push_notifier?)

  included do
    fetch :ownerships, after: :user do |user, **|
      user.ownerships.by_indexed_gem_name.preload(:rubygem).strict_loading.map do |ownership|
        OwnershipRow.new(ownership.id, ownership.rubygem.name, ownership.push_notifier?, ownership.owner_notifier?)
      end.freeze
    end

    fetch :memberships, after: :user do |user, **|
      user.memberships.confirmed.by_organization_handle.preload(:organization).strict_loading.map do |membership|
        MembershipRow.new(membership.id, membership.organization.handle, membership.push_notifier?)
      end.freeze
    end
  end
end
