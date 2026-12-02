# frozen_string_literal: true

class GemDirectoryPage < ViewGraph
  fetch :gems do |scope:, total: nil, **|
    scope = scope.preload(:latest_version, :gem_download).strict_loading
    cards = GemCard.for_gems(scope)
    PageSlice.new(cards, scope.current_page, scope.limit_value, total || scope.total_count, scope.model.model_name)
  end
end
