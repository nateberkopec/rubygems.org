# frozen_string_literal: true

require "rails"
require "active_record"
require "concurrent"

class ViewGraph
  class_attribute :sources, instance_accessor: false, default: {}.freeze

  def self.input(*names)
    names.each do |name|
      raise ArgumentError, "Duplicate field: #{name}" if method_defined?(name) || private_method_defined?(name)
      define_method(name) { @inputs.fetch(name) }
    end
  end

  def self.fetch(name, after: [], &loader)
    raise ArgumentError, "Expected a loader for #{name}" unless loader
    raise ArgumentError, "Duplicate field: #{name}" if method_defined?(name) || private_method_defined?(name)

    parents = Array(after).dup.freeze
    parents.each { |parent| sources.fetch(parent) }
    self.sources = sources.merge(name => [parents, loader].freeze).freeze
    define_method(name) { @nodes.fetch(name).value! }
  end

  def self.start(**inputs)
    new(**inputs)
  end

  private_class_method :new, :input, :fetch, :sources=

  def initialize(**inputs)
    @inputs = inputs.freeze
    plan = Fetches.new unless self.class.sources.empty?
    @nodes = self.class.sources.each_with_object({}) do |(name, (parents, loader)), nodes|
      nodes[name] = plan.fetch(after: nodes.fetch_values(*parents)) { |*values| loader.call(*values, **inputs) }
    end.freeze
    freeze
  end
end

require_relative "view_graph/executors"
require_relative "view_graph/fetches"
require_relative "view_graph/render_guard"
require_relative "view_graph/rendering"
