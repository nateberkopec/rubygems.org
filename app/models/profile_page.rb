# frozen_string_literal: true

class ProfilePage < ViewGraph
  Header = Data.define(:id, :display_handle, :display_id, :full_name, :email, :twitter_username, :own?)

  input :profile, :sort, :sort_options
  fetch(:gem_count) { |user:, **| user.total_rubygems_count }
  fetch(:download_count) { |user:, **| user.total_downloads_count }
  fetch(:gems) { |scope:, **| PageSlice.from(scope) { |gem| GemSummary.from(gem) } }

  def self.header(user, viewer)
    own = user == viewer
    Header.new(user.id, user.display_handle, user.display_id, user.full_name, (user.email if own || user.public_email?), user.twitter_username, own)
  end
end
