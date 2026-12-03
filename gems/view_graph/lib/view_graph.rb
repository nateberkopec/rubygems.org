# frozen_string_literal: true

require "rails"
require "active_record"
require "concurrent"

class ViewGraph
  class_attribute :sources, instance_accessor: false, default: {}.freeze

  class_attribute :input_fields, instance_accessor: false, default: {}.freeze

  def self.input(*names, &prepare)
    raise ArgumentError, "Expected one computed input" if prepare && names.size != 1
    names.each do |name|
      raise ArgumentError, "Duplicate field: #{name}" if method_defined?(name) || private_method_defined?(name)
      self.input_fields = input_fields.merge(name => prepare).freeze
      define_method(name) { @inputs.fetch(name) }
    end
  end

  def self.fetch(name, after: [], connection: true, &loader)
    raise ArgumentError, "Expected a loader for #{name}" unless loader
    raise ArgumentError, "Duplicate field: #{name}" if method_defined?(name) || private_method_defined?(name)

    parents = Array(after).dup.freeze
    parents.each { |parent| sources.fetch(parent) unless input_fields.key?(parent) }
    self.sources = sources.merge(name => [parents, connection, loader].freeze).freeze
    define_method(name) { @nodes.fetch(name).value! }
  end

  def self.start(**inputs)
    RenderGuard.check_start!(self)
    new(**inputs).freeze
  end

  private_class_method :input, :fetch, :sources=, :input_fields=

  def initialize(**inputs)
    @schedulers = {}
    @nodes = {}
    return if self.class.sources.empty? && self.class.input_fields.empty?

    RenderGuard.check_start!(self.class)
    prepare_fields(inputs)
  end

  private def prepare_fields(inputs)
    @inputs = inputs.dup
    self.class.input_fields.each { |name, prepare| @inputs[name] = prepare.call(**inputs) if prepare }
    @inputs.freeze
    sources = self.class.sources
    plan = Fetches.new(database: sources.any? { |_, (_, connection, _)| connection }) unless sources.empty?
    @nodes = sources.each_with_object({}) do |(name, (parents, connection, loader)), nodes|
      after = parents.map { |parent| nodes.fetch(parent) { Concurrent::Promises.fulfilled_future(@inputs.fetch(parent)) } }
      nodes[name] = plan.fetch(after:, connection:) { |*values| loader.call(*values, **inputs) }
    end
  end

  def fetch(name, after: [], connection: true, &loader)
    RenderGuard.check_start!(self.class)
    raise FrozenError, "Cannot register fields on a started plan" if frozen?
    raise ArgumentError, "Expected a loader for #{name}" unless loader
    raise ArgumentError, "Duplicate field: #{name}" if respond_to?(name, true)

    parents = Array(after).map { |parent| @nodes.fetch(parent) }
    pool = ActiveRecord::Base.connection_pool
    context = [connection, pool, ActiveRecord::Base.current_role, ActiveRecord::Base.current_shard, connection && pool.active_connection?]
    scheduler = @schedulers[context] ||= Fetches.new(database: connection)
    future = scheduler.fetch(after: parents, connection:, &loader)
    @nodes[name] = future
    define_singleton_method(name) { future.value! }
    self
  end
end

require_relative "view_graph/executors"
require_relative "view_graph/fetches"
require_relative "view_graph/render_guard"
require_relative "view_graph/guarded_rendering"
require_relative "view_graph/controller"
require_relative "view_graph/rendering"
