# frozen_string_literal: true

class GemOwnersPage < ViewGraph
  input :rubygem, :user
  fetch(:ownerships) { |rubygem:, **| rubygem.ownerships_including_unconfirmed.preload(:user, :authorizer).strict_loading.readonly.to_a.freeze }
  fetch(:add?) { |policy:, **| policy.add_owner? }
  fetch(:modify?) { |policy:, **| policy.update_owner? }
  fetch(:remove?) { |policy:, **| policy.remove_owner? }

  class Edit < ViewGraph
    input :rubygem, :ownership
    fetch(:display_id) { |ownership:, **| ownership.user.display_id }
  end
end
