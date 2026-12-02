# frozen_string_literal: true

class ExplorePage < ViewGraph
  SIZE = 5
  MOST_DEPENDED_ON_CACHE_KEY = "rubygems/explore/most_depended_on"

  fetch :release_ids do |window:|
    Version.latest.where(rubygem_id: Version.latest.where(created_at: window).select(:rubygem_id))
      .order(:rubygem_id).most_recent_first.pluck(Arel.sql("DISTINCT ON (rubygem_id) versions.id")).freeze
  end

  fetch :just_released, after: :release_ids do |ids, window:|
    GemCard.for_releases(releases.where(id: ids, created_at: window))
  end

  fetch :with_provenance, after: :release_ids do |ids, window:|
    GemCard.for_releases(releases.where(id: ids, created_at: window).with_provenance.reorder(created_at: :desc))
  end

  fetch :new_gems do |window:|
    ids = Rubygem.with_versions.with_one_version.where(created_at: window.begin..).reselect(:id)
    GemCard.for_releases(releases.where(rubygem_id: ids))
  end

  fetch :popular do
    GemCard.for_gems(gems.popular(Gemcutter::POPULAR_DAYS_LIMIT).limit(SIZE))
  end

  fetch :dependent_counts do
    Rails.cache.fetch(MOST_DEPENDED_ON_CACHE_KEY, expires_in: 1.day, race_condition_ttl: 5.minutes) do
      Rubygem.most_depended_on_counts(SIZE)
    end
  end

  fetch :most_depended_on, after: :dependent_counts do |counts|
    by_id = gems.with_versions.where(id: counts.keys).index_by(&:id)
    GemCard.for_gems(counts.keys.filter_map { |id| by_id[id] }, counts:)
  end

  def self.gems
    Rubygem.preload(:latest_version, :gem_download).strict_loading
  end

  def self.releases
    Version.joins(:gem_download).order("gem_downloads.count DESC", created_at: :desc)
      .preload(:gem_download, rubygem: :latest_version).strict_loading.limit(SIZE)
  end
  private_class_method :gems, :releases
end
