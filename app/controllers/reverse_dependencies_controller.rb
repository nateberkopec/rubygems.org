# frozen_string_literal: true

class ReverseDependenciesController < ApplicationController
  include LatestVersion

  before_action :find_rubygem, only: [:index]
  before_action :latest_version, only: [:index]
  before_action :set_page, only: [:index]

  layout "subject"

  def index
    render_page ReverseDependenciesPage.start(rubygem: @rubygem, version: @latest_version, query: params[:rdeps_query], number: @page)
    set_surrogate_key "gem/#{@rubygem.name}/reverse_dependencies"
    cache_expiry_headers(expiry: 60, fastly_expiry: 60) if cacheable_request?
  end
end
