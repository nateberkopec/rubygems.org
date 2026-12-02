# frozen_string_literal: true

module ApiActivityPage
  class Latest < ViewGraph
    fetch :body do
      Rubygem.preload(:linkset, :gem_download, latest_version: [:gem_download, dependencies: :rubygem])
        .joins(:latest_version).with_versions.order(created_at: :desc).limit(50)
        .map { |gem| gem.payload(gem.latest_version).as_json }
    end
  end

  class Versions < ViewGraph
    fetch :body do |scope:, include_version:|
      scope.preload(:gem_download, dependencies: :rubygem, rubygem: %i[linkset gem_download]).map do |version|
        payload = version.rubygem.payload(version)
        payload.merge!(version.as_json) if include_version
        payload.as_json
      end
    end
  end
end
