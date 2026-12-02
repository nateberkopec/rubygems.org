# frozen_string_literal: true

class Api::V1::AttestationsController < Api::BaseController
  before_action :find_version

  def show
    render_page ApiPayloadPage::Column.start(scope: @version.attestations, column: :body) do |page|
      respond_to { |format| format.json { render json: page.body } }
    end
  end

  private

  def find_version
    @version = Version.find_by(full_name: params.expect(:id).delete_suffix(".json")) ||
      render(plain: t(:this_rubygem_could_not_be_found), status: :not_found)
  end
end
