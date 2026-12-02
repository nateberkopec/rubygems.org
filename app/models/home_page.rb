# frozen_string_literal: true

class HomePage < ViewGraph
  fetch(:downloads_count) { GemDownload.total_count }
end
