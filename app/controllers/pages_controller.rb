# frozen_string_literal: true

class PagesController < ApplicationController
  before_action :find_page, only: :show

  def index
    add_breadcrumb t(".title")
    render_page
  end

  def show
    add_breadcrumb t("pages.index.title"), pages_path
    add_breadcrumb t("pages.#{@page}.title")
    render_page template: @page
  end

  private

  def find_page
    id = params[:id]
    raise ActionController::RoutingError, "Page not found" unless Gemcutter::PAGES.include?(id)
    @page = id
  end
end
