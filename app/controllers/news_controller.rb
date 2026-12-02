# frozen_string_literal: true

class NewsController < ApplicationController
  before_action -> { set_page Gemcutter::NEWS_MAX_PAGES }

  def show
    render_news Rubygem.news(Gemcutter::NEWS_DAYS_LIMIT)
  end

  def popular
    @title = t(".title")
    render_news Rubygem.popular(Gemcutter::POPULAR_DAYS_LIMIT)
  end

  private

  def render_news(scope)
    add_breadcrumb t(".title")
    gems = scope.page(@page).per(Gemcutter::NEWS_PER_PAGE)
    render_page GemDirectoryPage.start(scope: gems, total: Gemcutter::NEWS_MAX_PAGES * Gemcutter::NEWS_PER_PAGE), template: :show
  end
end
