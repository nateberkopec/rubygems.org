# frozen_string_literal: true

class Api::V1::DownloadsController < Api::BaseController
  def index
    render_page DownloadsPage::Total.start do |page|
      respond_to do |format|
        format.any(:all) { render plain: page.total }
        format.json { render json: { total: page.total } }
        format.yaml { render plain: { total: page.total }.to_yaml }
      end
    end
  end

  def show
    version = Version.select(:id, :rubygem_id).find_by(full_name: params[:id])
    return render plain: t(:this_rubygem_could_not_be_found), status: :not_found unless version
    respond_with_data DownloadsPage::ForVersion.start(version:)
  end

  def top
    render plain: "This endpoint is not supported anymore", status: :gone
  end

  def all
    respond_with_data DownloadsPage::Ranked.start
  end

  private

  def respond_with_data(plan)
    render_page plan do |page|
      respond_to do |format|
        format.json { render json: page.body }
        format.yaml { render plain: page.body.to_yaml }
      end
    end
  end
end
