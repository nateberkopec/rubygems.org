# frozen_string_literal: true

class Organizations::GemsController < Organizations::BaseController
  include GemSortable

  skip_before_action :redirect_to_signin, only: %i[index]
  before_action :set_gem_sort, only: :index
  before_action :set_page, only: :index

  layout "subject"

  def index
    render_organization OrganizationPage::Gems, sort: @gem_sort, sort_options: @gem_sort_options, number: @page, filter: params[:gem_filter]
  end
end
