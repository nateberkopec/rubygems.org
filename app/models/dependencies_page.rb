# frozen_string_literal: true

class DependenciesPage < GemSidebar::Full
  fetch(:dependencies) { |version:, **| DependencyList.rows(version) if version.indexed? }
  fetch(:dependencies?, after: :dependencies) { |rows, **| rows.present? }
  fetch :reverse_dependencies do |rubygem:, version:, **|
    next unless version.indexed?
    rubygem.unique_reverse_dependencies.by_downloads.preload(:gem_download, :most_recent_version).strict_loading.limit(10)
      .map { |gem| GemSummary.from(gem) }.freeze
  end
end
