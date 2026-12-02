# frozen_string_literal: true

class DependenciesController < ApplicationController
  include LatestVersion

  before_action :find_rubygem, only: [:show]
  before_action :latest_version_by_slug, only: [:show]

  layout "subject"

  def show
    respond_to do |format|
      format.json do
        page = DependencyList.start(rubygem: @rubygem, version: @latest_version)
        ViewGraph::RenderGuard.check("dependencies/show.json") do
          render json: { run_html: render_scope(page, "runtime"), dev_html: render_scope(page, "development") }
        end
      end
      format.html do
        page = DependenciesPage.start(rubygem: @rubygem, version: @latest_version, user: current_user)
        add_breadcrumbs(page)
        render_page page
      end
    end
    set_surrogate_key "gem/#{@rubygem.name}/dependencies"
    cache_expiry_headers(expiry: 60, fastly_expiry: 60) if cacheable_request?
  end

  private

  def add_breadcrumbs(page)
    add_breadcrumb @rubygem.name, rubygem_path(@rubygem.slug)
    if page.latest?
      add_breadcrumb t("breadcrumbs.latest_version", version: @latest_version.slug), rubygem_path(@rubygem.slug)
    else
      add_breadcrumb @latest_version.slug, rubygem_version_path(@rubygem.slug, @latest_version.slug)
    end
    add_breadcrumb t("rubygems.show.tabs.dependencies")
  end

  def render_scope(page, scope)
    local_var = { scope:, dependencies: page.dependencies, gem_name: page.rubygem.name }
    self.class.renderer.new(request.env).render(partial: "dependencies/dependencies", formats: [:html], locals: local_var)
  end
end
