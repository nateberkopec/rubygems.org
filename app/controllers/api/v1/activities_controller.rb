# frozen_string_literal: true

class Api::V1::ActivitiesController < Api::BaseController
  before_action :set_activity_headers

  def latest
    render_payload ApiActivityPage::Latest.start
  end

  def just_updated
    render_payload ApiActivityPage::Versions.start(scope: Version.just_updated(50), include_version: false)
  end

  private

  def set_activity_headers
    set_surrogate_key "api/v1/activities"
    cache_expiry_headers
  end
end
