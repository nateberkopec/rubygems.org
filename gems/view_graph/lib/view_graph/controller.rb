module ViewGraph::Controller
  extend ActiveSupport::Concern
  include ViewGraph::GuardedRendering

  included { helper_method :page }

  private

  def view_graph
    @view_graph ||= ViewGraph.new
  end
  alias page view_graph
end
