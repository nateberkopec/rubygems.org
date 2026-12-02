# frozen_string_literal: true

module FeatureFlagRendering
  def view_response(name)
    ViewGraph::RenderGuard.check("flipper/#{name}") { super }
  end

  module List
    def get
      @flipper = FeatureFlagPage::List.start(adapter: flipper.adapter).reader
      super
    end
  end

  module Detail
    def get
      @flipper = FeatureFlagPage::Detail.start(adapter: flipper.adapter, name: feature_name).reader
      super
    end
  end

  module Settings
    def get
      @flipper = FeatureFlagPage::Settings.start(adapter: flipper.adapter).reader
      super
    end
  end
end
