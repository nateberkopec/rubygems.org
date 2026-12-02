# frozen_string_literal: true

class DependencyList < ViewGraph
  input :rubygem
  fetch(:dependencies) { |version:, **| rows(version) }

  def self.rows(version)
    version.dependencies.strict_loading.preload(rubygem: :public_versions_for_dependencies).group_by(&:scope).transform_values do |group|
      group.map do |dependency|
        if dependency.unresolved_name.nil? && dependency.rubygem
          [dependency.rubygem.name, resolve(dependency, version.platform), dependency.requirements].freeze
        else
          [dependency.name, nil, dependency.requirements].freeze
        end
      end.freeze
    end.freeze
  end

  def self.resolve(dependency, platform)
    name = dependency.rubygem.name
    requirements = Gem::Dependency.new(name, dependency.clean_requirements.split(/\s*,\s*/))
    matches = dependency.rubygem.public_versions_for_dependencies.select { |v| requirements.match?(name, v.number) }
    (matches.detect { |v| Gem::Platform.new(platform) == Gem::Platform.new(v.platform) } || matches.first)&.slug
  end
  private_class_method :resolve
end
