# frozen_string_literal: true

class OnboardingPage < ViewGraph
  input :form, :creator
  fetch(:selected_names) { |form:, **| form.selected_rubygems.pluck(:name).freeze }
  fetch :invites do |form:, **|
    rows = form.invites.to_a
    ActiveRecord::Associations::Preloader.new(records: rows, associations: :user).call
    rows.freeze
  end

  fetch :approved_invites, after: :invites do |rows, form:, creator:, **|
    owner = OrganizationInvite.new(user: creator, role: :owner)
    [owner, *form.approved_invites(rows)].freeze
  end

  class Gems < self
    fetch(:available) { |form:, **| form.available_rubygems.readonly.to_a.freeze }
  end
end
