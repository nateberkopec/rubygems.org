# frozen_string_literal: true

class SearchesController < ApplicationController
  include GemSortable

  before_action -> { set_page Gemcutter::SEARCH_MAX_PAGES }, only: :show
  before_action -> { set_gem_sort(options: ElasticSearcher::SORTS.keys, default: "relevance") }, only: :show

  rescue_from SearchQuerySanitizer::QueryTooLongError,
              SearchQuerySanitizer::MalformedQueryError, with: :render_invalid_query

  def show
    searcher = ElasticSearcher.new(params[:query], page: @page, sort: @gem_sort) if params[:query].present?
    add_breadcrumb(t(".title"), root_path) if searcher
    render_search(searcher:)
  end

  def advanced
    render_page
  end

  private

  def render_invalid_query
    render_search(error: "Invalid search query. Please simplify your search and try again.")
  end

  def render_search(searcher: nil, error: nil)
    render_page SearchPage.start(searcher:, error:, query: params[:query], sort: @gem_sort, sort_options: @gem_sort_options,
      yanked_filter: params[:yanked] == "true")
  end
end
