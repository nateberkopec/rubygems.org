# frozen_string_literal: true

module CompactIndexPage
  class Names < ViewGraph
    fetch(:body) { CompactIndex.names(GemInfo.ordered_names) }
  end

  class Versions < ViewGraph
    fetch(:updated_at, connection: false) { |path:| CompactIndex::VersionsFile.new(path).updated_at }
    fetch(:updates, after: :updated_at) { |date, **| GemInfo.compact_index_versions(date, version: GemInfo::CURRENT_VERSION) }
    fetch(:body, after: :updates, connection: false) { |updates, path:| CompactIndex.versions(CompactIndex::VersionsFile.new(path), updates) }
  end

  class Info < ViewGraph
    fetch(:body) { |name:| CompactIndex.info(GemInfo.new(name).compact_index_info(version: GemInfo::CURRENT_VERSION)) }
  end
end
