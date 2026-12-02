# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    respond_to do |format|
      format.html { render_page HomePage.start }
    end
    set_surrogate_key "homepage"
    cache_expiry_headers(expiry: 60.seconds, fastly_expiry: 60.seconds) if cacheable_request?
  end
end
