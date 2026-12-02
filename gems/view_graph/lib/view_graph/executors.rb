# frozen_string_literal: true

module ViewGraph::Executors
  @pools = Concurrent::Map.new
  @requested = Integer(ENV.fetch("VIEW_GRAPH_CONNECTIONS")) if ENV.key?("VIEW_GRAPH_CONNECTIONS")
  raise ArgumentError, "VIEW_GRAPH_CONNECTIONS must be positive" if @requested && !@requested.positive?

  def self.for(pool)
    @pools.compute_if_absent(pool) do
      limit = [@requested, pool.max_connections].compact.min
      raise ArgumentError, "Set VIEW_GRAPH_CONNECTIONS for an unlimited database pool" unless limit
      limit == 1 ? :immediate : Concurrent::ThreadPoolExecutor.new(min_threads: 0, max_threads: limit)
    end
  end
end
