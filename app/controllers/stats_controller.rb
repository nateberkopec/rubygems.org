# frozen_string_literal: true

class StatsController < ApplicationController
  before_action -> { set_page Gemcutter::STATS_MAX_PAGES }

  def index
    page_number = @page || Gemcutter::DEFAULT_PAGE
    prepare_totals
    page.fetch(:rankings) { StatsRankings.for_page(page_number) }
    add_breadcrumb t(".title")
  end

  private

  def prepare_totals
    page.fetch(:gems) { Rubygem.total_count }
    page.fetch(:users) { User.count }
    page.fetch(:downloads) { GemDownload.total_count }
  end
end
