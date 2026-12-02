# frozen_string_literal: true

module ViewGraph::Rendering
  def render_to_body(...)
    ViewGraph::RenderGuard.check("#{controller_path}/#{action_name}") { super }
  end

  protected

  def render_page(page = ViewGraph.start, template: action_name, view: nil, **options)
    ViewGraph::RenderGuard.check("#{controller_path}/#{template}") do
      return yield(page) if block_given?
      view ? render(view.new(page:), **options) : render(template, locals: { page: }, **options)
    end
  end
end
