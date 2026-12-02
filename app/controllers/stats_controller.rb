# frozen_string_literal: true

class StatsController < ApplicationController
  before_action -> { set_page Gemcutter::STATS_MAX_PAGES }

  def index
    stats = StatsPage.start(page: @page || Gemcutter::DEFAULT_PAGE)
    add_breadcrumb t(".title")
    ViewGraph::RenderGuard.check("stats/index") { render :index, locals: { stats: } }
  end
end
