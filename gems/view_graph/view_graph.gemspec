# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "view_graph"
  spec.version = "0.1.0"
  spec.authors = ["RubyGems.org contributors"]
  spec.summary = "Eager, dependency-aware data fetching for Rails views"
  spec.license = "MIT"
  spec.metadata["rubygems_mfa_required"] = "true"
  spec.homepage = "https://github.com/nateberkopec/rubygems.org/tree/nb/app-view-graphs/gems/view_graph"
  spec.required_ruby_version = ">= 4.0"
  spec.files = Dir.chdir(__dir__) { Dir["lib/**/*.rb", "README.md", "MIT-LICENSE"] }
  spec.add_dependency "activerecord", "~> 8.1"
  spec.add_dependency "concurrent-ruby", "~> 1.3"
  spec.add_dependency "railties", "~> 8.1"
end
