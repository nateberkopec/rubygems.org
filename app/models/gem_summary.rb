# frozen_string_literal: true

GemSummary = Data.define(:name, :slug, :downloads, :most_recent_version) do
  def self.from(gem)
    version = gem.most_recent_version
    release = GemSummary::Release.new(version.number, version.summary, version.description, version.authored_at, version.rely_on_built_at?) if version
    new(gem.name, gem.slug, gem.downloads, release)
  end
end

GemSummary::Release = Data.define(:number, :summary, :description, :authored_at, :rely_on_built_at?)
