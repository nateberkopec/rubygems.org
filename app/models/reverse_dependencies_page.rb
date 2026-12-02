# frozen_string_literal: true

class ReverseDependenciesPage < GemSidebar
  Window = Data.define(:records, :current_page, :prev_page, :next_page) do
    delegate :each, :empty?, to: :records
  end

  fetch :dependencies do |rubygem:, query:, number:, **|
    scope = rubygem.unique_reverse_dependencies.by_downloads.preload(:gem_download, :most_recent_version)
    scope = scope.legacy_search(query) if query.is_a?(String)
    scope = scope.strict_loading.page(number).without_count
    records = scope.map { |gem| GemSummary.from(gem) }.freeze
    Window.new(records, scope.current_page, scope.prev_page, scope.next_page)
  end
end
