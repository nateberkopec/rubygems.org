# frozen_string_literal: true

class OrganizationPage < ViewGraph
  input :organization

  fetch(:reservations_link?) { |policy:, **| policy.list_gem_name_reservations? }
  fetch(:teams_link?) { |policy:, organization:, **| FeatureFlag.enabled?(FeatureFlag::ORGANIZATION_TEAMS, organization) && policy.list_teams? }
  fetch(:settings_link?) { |policy:, **| policy.edit? }

  class Gems < self
    input :sort, :sort_options
    fetch(:gem_count) { |organization:, **| organization.rubygems.with_versions.count }
    fetch :gems do |organization:, sort:, filter:, number:, **|
      scope = organization.rubygems.with_versions.name_matches(filter).sorted_by(sort).page(number).preload(:most_recent_version, :gem_download)
      PageSlice.from(scope.strict_loading) { |gem| GemSummary.from(gem) }
    end
  end

  class Dashboard < Gems
    fetch(:memberships) { |organization:, **| organization.memberships.preload(:user).strict_loading.readonly.to_a.freeze }
    fetch(:member?) { |user:, organization:, **| organization.user_is_member?(user) }
    fetch(:add_gem?) { |policy:, **| policy.add_gem? }
    fetch(:invite?) { |policy:, **| policy.invite_member? }
  end

  class Members < self
    fetch(:invite?) { |policy:, **| policy.invite_member? }
    fetch(:private_list?) { |policy:, **| policy.list_memberships? }
    fetch :memberships, after: :private_list? do |private_list, organization:, **|
      scope = private_list ? organization.memberships_including_unconfirmed : organization.memberships
      scope.preload(:user).strict_loading.readonly.to_a.freeze
    end
  end

  class MemberForm < self
    input :membership
    fetch(:member_user) { |membership:, **| membership.user }
    fetch(:invite?) { |policy:, **| policy.invite_member? }
  end

  class Teams < self
    fetch(:teams) { |organization:, **| organization.organization_teams.order(:name).readonly.to_a.freeze }
    fetch(:create_team?) { |policy:, **| policy.create_team? }
  end

  class Team < self
    input :team
  end

  class Reservations < self
    Row = Data.define(:id, :name, :removable?)

    fetch(:manage?) { |policy:, **| policy.manage_gem_name_reservations? }
    fetch :reservations do |organization:, user:, number:, per:, **|
      scope = organization.gem_name_reservations.order(:name).page(number).per(per)
      PageSlice.from(scope) { |record| Row.new(record.id, record.name, Pundit.policy!(user, record).destroy?) }
    end
  end

  class ReservationForm < self
    input :reservation
    fetch(:remaining) { |organization:, **| organization.gem_name_reservations_remaining unless organization.gem_name_reservations_unlimited? }
  end

  class Invitation < ViewGraph
    input :organization, :membership
  end
end
