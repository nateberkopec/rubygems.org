# frozen_string_literal: true

class ViewGraph::RenderGuard
  class UndeclaredQuery < StandardError; end

  def self.check(template, &render)
    return yield if !Rails.env.local? || Thread.current[:view_graph_render_guard]

    renderer = Fiber.current
    check = lambda do |event|
      next unless renderer.equal?(Fiber.current)
      next if event.payload[:name] == "SCHEMA"

      name = event.payload[:name]
      name = "CACHE #{name}" if event.payload[:cached]
      raise UndeclaredQuery, "#{template} issued #{name} during render: #{event.payload[:sql]}"
    end

    Thread.current[:view_graph_render_guard] = true
    begin
      ActiveSupport::Notifications.subscribed(check, "sql.active_record", &render)
    ensure
      Thread.current[:view_graph_render_guard] = nil
    end
  end
end
