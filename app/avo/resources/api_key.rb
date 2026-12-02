# frozen_string_literal: true

class Avo::Resources::ApiKey < Avo::BaseResource
  self.title = :name
  self.includes = %i[owner api_key_rubygem_scope ownership oidc_id_token]

  class ExpiredFilter < Avo::Filters::ScopeBooleanFilter; end
  class TrustedPublisherFilter < Avo::Filters::ScopeBooleanFilter; end

  def actions
    action Avo::Actions::ChangeApiKeyName
    action Avo::Actions::RevokeApiKey
  end

  def filters
    filter ExpiredFilter, arguments: { default: { expired: false, unexpired: true } }
    filter TrustedPublisherFilter, arguments: { default: { trusted_publisher: true, not_trusted_publisher: true } }
  end

  def fields
    main_panel do
      field :id, as: :id, hide_on: :index

      field :name, as: :text, link_to_resource: true
      field :hashed_key, as: :text, visible: -> { false }
      field :user, as: :belongs_to, visible: -> { false }
      field :owner, as: :belongs_to,
        polymorphic_as: :owner,
        types: [::User, ::OIDC::TrustedPublisher::GitHubAction]
      field :last_accessed_at, as: :date_time
      field :soft_deleted_at, as: :date_time
      field :soft_deleted_rubygem_name, as: :text
      field :expires_at, as: :date_time

      field :enabled_scopes, as: :tags

      sidebar do
        field :permissions, as: :heading

        %i[index_rubygems push_rubygem yank_rubygem add_owner remove_owner access_webhooks show_dashboard].each do |scope|
          field scope, as: :boolean, for_attribute: :scopes, format_using: -> { value.include?(scope) }
        end
        field :mfa, as: :boolean
      end
    end

    field :api_key_rubygem_scope, as: :has_one
    field :ownership, as: :has_one, components: { show_component: Avo::ReadOnlyHasOneComponent }
    field :oidc_id_token, as: :has_one
  end
end
