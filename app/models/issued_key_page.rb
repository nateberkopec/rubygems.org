# frozen_string_literal: true

class IssuedKeyPage < ViewGraph
  input :key, :name, :scopes, :expires_at, :owner
  fetch(:gem_payload) { |api_key:, **| api_key.rubygem&.as_json }

  def self.for(api_key, key:, owner: nil)
    start(api_key:, key:, name: api_key.name, scopes: api_key.scopes, expires_at: api_key.expires_at, owner:)
  end

  def body
    { rubygems_api_key: key, name:, scopes:, gem: gem_payload, owner:, expires_at: }.compact
  end
end
