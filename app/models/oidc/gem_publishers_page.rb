# frozen_string_literal: true

class OIDC::GemPublishersPage < GemSidebar::Full
  fetch :trusted_publishers do |rubygem:, number:, **|
    scope = rubygem.oidc_rubygem_trusted_publishers.preload(:trusted_publisher).page(number)
    PageSlice.from(scope.strict_loading.readonly)
  end

  class NewForm < GemSidebar::Full
    fetch :workflow, after: :github, connection: false do |github, **|
      next unless github
      files = Octokit.contents("#{github[:user]}/#{github[:repo]}", path: ".github/workflows")
      names = files.select { |file| file.type == "file" }.map(&:name).grep(/\.ya?ml\z/)
      names.max_by { |path| [path.include?("release") ? 1 : 0, path.include?("push") ? 1 : 0] }
    rescue Octokit::NotFound, Octokit::InvalidRepository
      nil
    end
    fetch :publisher, after: %i[github workflow] do |github, workflow, rubygem:, **|
      action = OIDC::TrustedPublisher::GitHubAction.new(repository_owner: github&.fetch(:user), repository_name: github&.fetch(:repo),
workflow_filename: workflow)
      OIDC::RubygemTrustedPublisher.new(rubygem:, trusted_publisher: action)
    end
  end

  class Form < GemSidebar::Full
    input :publisher
  end
end
