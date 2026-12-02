# frozen_string_literal: true

class ViewGraph::Fetches
  def initialize(database:)
    @role = ActiveRecord::Base.current_role
    @shard = ActiveRecord::Base.current_shard
    @pool = ActiveRecord::Base.connection_pool
    pinned = database && (@pool.active_connection? || @pool.with_connection(&:transaction_open?))
    @executor = pinned ? :immediate : ViewGraph::Executors.for(@pool)
  end

  def fetch(after:, connection:)
    task = lambda do |*values|
      Rails.application.executor.wrap do
        ActiveRecord::Base.connected_to(role: @role, shard: @shard, prevent_writes: true) do
          connection ? @pool.with_connection { yield(*values) } : yield(*values)
        end
      end
    end

    return Concurrent::Promises.future_on(@executor, &task) if after.empty?

    Concurrent::Promises.zip(*after).then_on(@executor, &task)
  end
end
