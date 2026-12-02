# frozen_string_literal: true

class StatsController < ApplicationController
  before_action -> { set_page Gemcutter::STATS_MAX_PAGES }

  def index
    page = StatsPage.start(page: @page || Gemcutter::DEFAULT_PAGE)
    add_breadcrumb t(".title")
    render_page page
  end
end
