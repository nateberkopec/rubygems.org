# frozen_string_literal: true

class StatsPage < ViewGraph
  GemRow = Data.define(:name, :slug, :downloads)

  Rankings = Data.define(:records, :current_page, :maximum) do
    def limit_value = Gemcutter::STATS_PER_PAGE
    def total_pages = Gemcutter::STATS_MAX_PAGES
    def total_count = total_pages * limit_value
    def offset_value = (current_page - 1) * limit_value
    def out_of_range? = current_page > total_pages
  end

  fetch(:gems) { Rubygem.total_count }
  fetch(:users) { User.count }
  fetch(:downloads) { GemDownload.total_count }

  fetch :rankings do |page:|
    ranked = Rubygem.by_downloads.page(page).per(Gemcutter::STATS_PER_PAGE).select("rubygems.name, gem_downloads.count AS download_count")
    gems = Rubygem.from(ranked, :ranked).strict_loading.order("ranked.download_count DESC")
      .select("ranked.*, (#{GemDownload::MAXIMUM_COUNT_SQL}) AS maximum").to_a
    rows = gems.map { |gem| GemRow.new(gem.name.freeze, gem.slug.freeze, gem.download_count || 0) }
    Rankings.new(rows.freeze, page, gems.first&.maximum.to_i)
  end
end
