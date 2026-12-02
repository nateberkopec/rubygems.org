# frozen_string_literal: true

class Api::V1::VersionsController < Api::BaseController
  before_action :find_rubygem, only: :show

  def show
    return unless stale?(@rubygem)

    cache_expiry_headers
    set_surrogate_key "gem/#{@rubygem.name}"

    page = ApiPayloadPage::Collection.start(scope: @rubygem.public_versions.includes(:gem_download))
    if page.body.present?
      render_payload page
    else
      render plain: t(:this_rubygem_could_not_be_found), status: :not_found
    end
  end

  def latest
    cache_expiry_headers
    set_surrogate_key "gem/#{params[:id]}"

    render_page ApiPayloadPage::LatestNumber.start(name: params[:id]) do |page|
      render json: { "version" => page.number || "unknown" }, callback: params["callback"]
    end
  end

  def reverse_dependencies
    cache_expiry_headers(fastly_expiry: 30)

    render_payload ApiPayloadPage::Column.start(scope: Version.reverse_dependencies(params[:id]), column: :full_name)
  end
end
