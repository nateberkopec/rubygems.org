module ViewGraph::GuardedRendering
  def render_to_body(...)
    ViewGraph::RenderGuard.check("#{controller_path}/#{action_name}") { super }
  end
end
