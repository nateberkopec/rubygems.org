# frozen_string_literal: true

# This controller has been generated to enable Rails' resource routes.
# More information on https://docs.avohq.io/2.0/controllers.html
class Avo::AuditsController < Avo::ResourcesController
  def show
    super
    @event_page = @audit_page = AdminAuditPage.start(audit: @record)
  end

  private

  attr_reader :audit_page

  helper_method :audit_page
end
