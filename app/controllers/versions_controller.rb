# frozen_string_literal: true

class VersionsController < ApplicationController
  before_action :find_rubygem

  layout "subject", only: %i[show index]

  def index
    set_page
    return if performed?
    respond_to do |format|
      format.atom do
        scope = @rubygem.versions.by_display_order.page(@page).per(Gemcutter::VERSIONS_PER_PAGE)
        render_page VersionFeedPage.start(scope:, title: "Rubygems | Latest Versions for #{@rubygem.name}"), template: "versions/feed"
      end
      format.html do
        version = @rubygem.most_recent_version
        if version
          add_breadcrumb @rubygem.name, rubygem_path(@rubygem.slug)
          add_breadcrumb t("breadcrumbs.versions")
        end
        render_page VersionsIndexPage.start(rubygem: @rubygem, version:, user: current_user, number: @page)
      end
    end
    set_surrogate_key "gem/#{@rubygem.name}/versions"
    cache_expiry_headers(expiry: 60, fastly_expiry: 60) if cacheable_request?
  end

  def show
    @latest_version  = @rubygem.find_version_by_slug!(params[:id])
    @versions        = @rubygem.public_versions_with_extra_version(@latest_version)
    start_gem_sidebar
    @previous_version, @next_version = @latest_version.previous_and_next_in_display_order
    @advisories = @rubygem.advisories.visible.to_a
    @on_version_page = true
    add_breadcrumb @rubygem.name, rubygem_path(@rubygem.slug)
    if @latest_version == @rubygem.most_recent_version
      add_breadcrumb t("breadcrumbs.latest_version", version: @latest_version.display_id)
    else
      add_breadcrumb @latest_version.display_id
    end
    render "rubygems/show"
    set_surrogate_key "gem/#{@rubygem.name}"
    cache_expiry_headers(expiry: 60, fastly_expiry: 60) if cacheable_request?
  end
end
