# frozen_string_literal: true

class VersionFeedPage < ViewGraph
  Entry = Data.define(:title, :gem_slug, :slug, :gem_updated_at, :created_at, :authors, :summary, :description)

  input :title
  fetch :entries do |scope:, **|
    scope.preload(:rubygem).strict_loading.map do |version|
      Entry.new(version.to_title, version.rubygem.slug, version.slug, version.rubygem.updated_at, version.created_at,
        version.authors, (version.summary if version.summary?), version.description)
    end.freeze
  end
end
