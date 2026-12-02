# frozen_string_literal: true

class GemCard < Data.define(:name, :latest_version, :downloads, :release, :dependents)
  Badge = Data.define(:number, :info)
  Release = Data.define(:number, :full_name, :downloads_count)

  def self.for_gems(gems, counts: {})
    build(gems.to_a, counts:) { |gem| [gem, nil] }
  end

  def self.for_releases(versions)
    build(versions.to_a) { |version| [version.rubygem, version] }
  end

  def self.build(records, counts: {}, &pair)
    pairs = records.map(&pair)
    missing = pairs.filter_map { |gem, _| gem.id unless gem.latest_version }
    fallback = Version.where(rubygem_id: missing).order(:rubygem_id, id: :desc)
      .select("DISTINCT ON (rubygem_id) versions.*").index_by(&:rubygem_id)

    pairs.map do |gem, version|
      latest = gem.latest_version || fallback.fetch(gem.id)
      card(gem, latest, version, counts[gem.id])
    end.freeze
  end
  def self.card(gem, latest, version, dependents)
    badge = Badge.new(latest.number, latest.info)
    release = Release.new(version.number, version.full_name, version.downloads_count) if version
    new(gem.name, badge, (gem.downloads unless release || dependents), release, dependents)
  end
  private_class_method :build, :card
end
