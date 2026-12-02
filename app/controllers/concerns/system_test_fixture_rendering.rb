# frozen_string_literal: true

module SystemTestFixtureRendering
  def system_test_entrypoint
    type = Mime::Type.lookup_by_extension(File.extname(@path).delete_prefix(".")) || Mime[:text]
    render_page(StaticFilePage.start(path: @path)) { |page| render body: page.body, content_type: type }
  end
end
