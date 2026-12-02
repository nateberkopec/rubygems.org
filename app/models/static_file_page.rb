# frozen_string_literal: true

class StaticFilePage < ViewGraph
  fetch(:body, connection: false) { |path:| File.read(path) }
end
