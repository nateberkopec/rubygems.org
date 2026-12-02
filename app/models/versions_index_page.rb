# frozen_string_literal: true

class VersionsIndexPage < GemSidebar::Full
  fetch(:advisories) { |rubygem:, **| rubygem.advisories.visible.to_a.freeze }
  fetch(:oldest_date) { |rubygem:, **| rubygem.versions.oldest_authored_at }
  fetch :versions do |rubygem:, number:, **|
    scope = rubygem.versions.by_display_order.page(number).per(Gemcutter::VERSIONS_PER_PAGE)
    PageSlice.from(scope.strict_loading.readonly)
  end
end
