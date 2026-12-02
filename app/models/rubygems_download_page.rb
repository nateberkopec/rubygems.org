# frozen_string_literal: true

class RubygemsDownloadPage < ViewGraph
  fetch(:release) { Rubygem.current_rubygems_release }
end
