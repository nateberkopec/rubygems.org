# frozen_string_literal: true

module DownloadsPage
  class Total < ViewGraph
    fetch(:total) { GemDownload.total_count }
  end

  class ForVersion < ViewGraph
    fetch :body do |version:|
      counts = GemDownload.where(rubygem_id: version.rubygem_id, version_id: [0, version.id]).pluck(:version_id, :count).to_h
      { total_downloads: counts.fetch(0, 0), version_downloads: counts.fetch(version.id, 0) }
    end
  end

  class Ranked < ViewGraph
    fetch :body do
      rows = GemDownload.most_downloaded_gems.limit(50).filter_map do |download|
        [download.version.attributes, download.count] if download.version
      end
      { gems: rows }
    end
  end
end
