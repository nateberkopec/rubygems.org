# frozen_string_literal: true

module CompactIndexPage
  class Names < ViewGraph
    fetch(:body) { CompactIndex.names(GemInfo.ordered_names) }
  end

  class Versions < ViewGraph
    fetch :body do |path:|
      file = CompactIndex::VersionsFile.new(path)
      updates = GemInfo.compact_index_versions(file.updated_at, version: GemInfo::CURRENT_VERSION)
      CompactIndex.versions(file, updates)
    end
  end

  class Info < ViewGraph
    fetch(:body) { |name:| CompactIndex.info(GemInfo.new(name).compact_index_info(version: GemInfo::CURRENT_VERSION)) }
  end
end
