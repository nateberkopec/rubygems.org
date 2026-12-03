# frozen_string_literal: true

class SearchPage < ViewGraph
  Result = Data.define(:error, :gems, :aggregations, :suggestions)
  Hit = Data.define(:name, :summary, :description, :downloads, :version)
  Yanked = Data.define(:slug, :name)

  class Hits < PageSlice
    def total_pages = [super, Gemcutter::SEARCH_MAX_PAGES].min
  end

  input :sort, :sort_options, :yanked_filter, :query

  fetch :result, connection: false do |searcher:, error: nil, **|
    message, result = searcher ? searcher.search : [error, nil]
    next Result.new(message, nil, nil, nil) unless result

    records = result.map { |hit| Hit.new(hit.name, hit.summary, hit.description, hit.downloads, hit.version) }.freeze
    gems = Hits.new(records, result.current_page, result.limit_value, result.total_count, Rubygem.model_name)
    suggestions = result.response.dig("suggest", "suggest_name", 0, "options") if records.empty?
    terms = suggestions.pluck("text").uniq.freeze if suggestions
    Result.new(nil, gems, result.response["aggregations"], terms)
  end

  fetch :yanked_gem, after: :result do |result, query:, **|
    next unless result.gems
    gem = Rubygem.name_is(query).first
    Yanked.new(gem.slug, gem.name) if gem && !gem.indexed_versions?
  end
end
