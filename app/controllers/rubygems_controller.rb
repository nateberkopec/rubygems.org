# frozen_string_literal: true

class RubygemsController < ApplicationController
  include LatestVersion

  before_action :show_reserved_gem, only: %i[show security_events]
  before_action :find_rubygem, only: %i[show security_events]
  before_action :latest_version, only: %i[show security_events]
  before_action :set_page, only: :index
  before_action :redirect_to_signin, unless: :signed_in?, only: %i[security_events]

  layout "subject", only: %i[show security_events]

  def index
    respond_to do |format|
      format.html do
        @letter = Rubygem.letterize(gem_params[:letter])
        add_breadcrumb t(".title")
        render_page GemDirectoryPage.start(scope: Rubygem.letter(@letter).page(@page))
      end
      format.atom do
        scope = Version.published.limit(Gemcutter::DEFAULT_PAGINATION)
        render_page VersionFeedPage.start(scope:, title: "Rubygems | Latest Gems"), template: "versions/feed"
      end
    end
    set_surrogate_key "gems/index"
    cache_expiry_headers(expiry: 60, fastly_expiry: 60) if cacheable_request?
  end

  def show
    page = GemDetailPage.start(rubygem: @rubygem, version: @latest_version, user: current_user, locked: false)
    if page.versions.any?
      add_breadcrumb @rubygem.name, rubygem_path(@rubygem.slug)
      add_breadcrumb t("breadcrumbs.latest_version", version: @latest_version.display_id)
      render_page page
    else
      add_breadcrumb @rubygem.name
      render_page page, template: "show_yanked"
    end
    set_surrogate_key "gem/#{@rubygem.name}"
    cache_expiry_headers(expiry: 60, fastly_expiry: 60) if cacheable_request?
  end

  def security_events
    authorize @rubygem, :show_events?
    add_breadcrumb @rubygem.name, rubygem_path(@rubygem.slug)
    add_breadcrumb t(".title")
    render_page SecurityEventsPage::ForGem.start(rubygem: @rubygem, version: @latest_version, user: current_user, number: params[:page])
  end

  def explore
    add_breadcrumb t(".breadcrumb")
    render_page ExplorePage.start(window: Gemcutter::NEWS_DAYS_LIMIT.ago..Time.current)
    set_surrogate_key "explore"
    cache_expiry_headers(expiry: 60, fastly_expiry: 60) if cacheable_request?
  end

  private

  def show_reserved_gem
    return unless GemNameReservation.reserved?(params[:id])
    @reserved_gem = params.expect(:id).downcase
    render "reserved"
  end

  def gem_params
    params.permit(:letter, :format, :page)
  end
end
