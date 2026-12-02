# frozen_string_literal: true

class StatsPage
  GemRow = Data.define(:name, :slug, :downloads)

  Rankings = Data.define(:records, :current_page) do
    def limit_value = Gemcutter::STATS_PER_PAGE
    def total_pages = Gemcutter::STATS_MAX_PAGES
    def total_count = total_pages * limit_value
    def offset_value = (current_page - 1) * limit_value
    def out_of_range? = current_page > total_pages
  end

  def initialize(page)
    plan = ViewFetches.new(Rails.application.config.x.stats_executor)
    @rankings = plan.fetch do
      gems = Rubygem.by_downloads.page(page).per(Gemcutter::STATS_PER_PAGE)
        .strict_loading.select("rubygems.name, gem_downloads.count AS download_count")
      rows = gems.map { |gem| GemRow.new(gem.name.freeze, gem.slug.freeze, gem.download_count || 0) }
      Rankings.new(rows.freeze, page)
    end
    @maximum = plan.fetch(after: @rankings) { |rankings| GemDownload.most_downloaded_gem_count unless rankings.records.empty? }
    @gems = plan.fetch { Rubygem.total_count }
    @users = plan.fetch { User.count }
    @downloads = plan.fetch { GemDownload.total_count }
    freeze
  end

  def rankings = @rankings.value!
  def maximum = @maximum.value!
  def gems = @gems.value!
  def users = @users.value!
  def downloads = @downloads.value!
end
