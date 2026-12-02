# frozen_string_literal: true

class ViewGraph::RenderGuard
  class UndeclaredQuery < StandardError; end

  def self.check(template, &render)
    return yield unless Rails.env.local?

    renderer = Fiber.current
    check = lambda do |event|
      next unless renderer.equal?(Fiber.current)
      next if event.payload[:name] == "SCHEMA"

      name = event.payload[:name]
      name = "CACHE #{name}" if event.payload[:cached]
      raise UndeclaredQuery, "#{template} issued #{name} during render: #{event.payload[:sql]}"
    end

    ActiveSupport::Notifications.subscribed(check, "sql.active_record", &render)
  end
end
