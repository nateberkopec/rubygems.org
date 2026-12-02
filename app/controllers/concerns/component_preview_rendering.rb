# frozen_string_literal: true

module ComponentPreviewRendering
  extend ActiveSupport::Concern

  included do
    around_action :with_preview_page, only: :show
  end

  module Arguments
    def render_args(name, params: {})
      page = Current.component_preview_page
      return super unless page && page.preview.equal?(self)
      page.arguments.fetch(name)
    end
  end

  private

  def with_preview_page(&action)
    return yield unless @target && @preview
    names = @target.scenarios.map(&:name)
    page = ComponentPreviewPage.start(preview: @preview, names:, params: preview_controller.params.to_h)
    Current.set(component_preview_page: page, &action)
  end
end
