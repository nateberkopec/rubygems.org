# frozen_string_literal: true

class ComponentPreviewPage < ViewGraph
  input :preview
  fetch :arguments do |preview:, names:, params:|
    names.index_with { |name| preview.preview_class.render_args(name, params:) }
  end
end
