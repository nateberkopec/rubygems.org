# frozen_string_literal: true

class OrganizationPage < ViewGraph
  input :organization

  input(:reservations_link?) { |policy:, **| policy.list_gem_name_reservations? }
  input(:teams_link?) { |policy:, organization:, **| FeatureFlag.enabled?(FeatureFlag::ORGANIZATION_TEAMS, organization) && policy.list_teams? }
  input(:settings_link?) { |policy:, **| policy.edit? }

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
    input(:add_gem?) { |policy:, **| policy.add_gem? }
    input(:invite?) { |policy:, **| policy.invite_member? }
  end

  class Members < self
    input(:invite?) { |policy:, **| policy.invite_member? }
    input(:private_list?) { |policy:, **| policy.list_memberships? }
    fetch :memberships, after: :private_list? do |private_list, organization:, **|
      scope = private_list ? organization.memberships_including_unconfirmed : organization.memberships
      scope.preload(:user).strict_loading.readonly.to_a.freeze
    end
  end

  class MemberForm < self
    input :membership
    fetch(:member_user) { |membership:, **| membership.user }
    input(:invite?) { |policy:, **| policy.invite_member? }
  end

  class Teams < self
    fetch(:teams) { |organization:, **| organization.organization_teams.order(:name).readonly.to_a.freeze }
    input(:create_team?) { |policy:, **| policy.create_team? }
  end

  class Team < self
    input :team
  end

  class Reservations < self
    input(:manage?) { |policy:, **| policy.manage_gem_name_reservations? }
    fetch :reservations do |organization:, number:, per:, **|
      scope = organization.gem_name_reservations.order(:name).page(number).per(per)
      PageSlice.from(scope.select(:id, :name).strict_loading.readonly)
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
