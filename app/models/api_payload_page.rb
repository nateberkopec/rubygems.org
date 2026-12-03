# frozen_string_literal: true

module ApiPayloadPage
  class Record < ViewGraph
    fetch(:body) { |record:| record.as_json }
  end

  class Lookup < ViewGraph
    fetch(:body) { |scope:, **conditions| scope.find_by!(conditions).as_json }
  end

  class Profile < ViewGraph
    fetch(:body) { |slug:| User.find_by_slug!(slug).as_json }
  end

  class Collection < ViewGraph
    fetch(:body) { |scope:| scope.as_json }
  end

  class Column < ViewGraph
    fetch(:body) { |scope:, column:| scope.pluck(column) }
  end

  class OwnedGems < ViewGraph
    fetch :body do |user:|
      user.rubygems.with_versions
        .preload(:linkset, :gem_download, most_recent_version: { dependencies: :rubygem, gem_download: nil })
        .strict_loading.as_json
    end
  end

  class WebHooks < ViewGraph
    fetch(:body) { |user:| user.all_hooks.as_json }
  end

  class Search < ViewGraph
    fetch(:body, connection: false) { |searcher:| searcher.api_search }
  end

  class Suggestions < ViewGraph
    fetch(:body, connection: false) { |searcher:| searcher.suggestions }
  end

  class Owners < ViewGraph
    fetch :body do |gem:|
      gem.ownerships.includes(:user).map { |ownership| ownership.user.payload.merge("role" => ownership.role) }
    end
  end

  class Checksums < ViewGraph
    fetch(:manifest) { |gem:, number:, platform:, ruby_abi:| gem.find_public_version(number, platform, ruby_abi)&.manifest }
    fetch(:file, after: :manifest, connection: false) { |manifest, **| manifest&.checksums_file }
  end

  class VersionDetail < ViewGraph
    fetch(:body) { |gem:, number:, platform:, ruby_abi:| gem.public_version_payload(number, platform, ruby_abi)&.as_json }
  end

  class LatestNumber < ViewGraph
    fetch :number do |name:|
      gem = Rubygem.find_by_name(name)
      gem.most_recent_version&.number if gem&.public_versions&.exists?
    end
  end
end
