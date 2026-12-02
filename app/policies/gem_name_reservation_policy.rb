# frozen_string_literal: true

class GemNameReservationPolicy < ApplicationPolicy
  class Scope < ApplicationPolicy::Scope
  end

  alias gem_name_reservation record
  delegate :organization, to: :gem_name_reservation

  def create?
    (organization && policy!(user, organization).manage_gem_name_reservations?) || deny(t(:forbidden))
  end

  alias new? create?
  alias destroy? create?
end
