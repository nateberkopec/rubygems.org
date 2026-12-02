# frozen_string_literal: true

class OIDC::GemPublishersPage < GemSidebar::Full
  fetch :trusted_publishers do |rubygem:, number:, **|
    scope = rubygem.oidc_rubygem_trusted_publishers.preload(:trusted_publisher).page(number)
    PageSlice.from(scope.strict_loading.readonly)
  end

  class Form < GemSidebar::Full
    input :publisher
  end
end
