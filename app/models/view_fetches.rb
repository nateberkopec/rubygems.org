# frozen_string_literal: true

class ViewFetches
  def initialize(executor)
    @role = ActiveRecord::Base.current_role
    @shard = ActiveRecord::Base.current_shard
    @pool = ActiveRecord::Base.connection_pool
    pinned = @pool.active_connection? || @pool.with_connection(&:transaction_open?)
    @executor = pinned ? Concurrent::ImmediateExecutor.new : executor
  end

  def fetch(after: nil)
    task = lambda do |*values|
      Rails.application.executor.wrap do
        ActiveRecord::Base.connected_to(role: @role, shard: @shard, prevent_writes: true) do
          @pool.with_connection { yield(*values) }
        end
      end
    end

    return after.then_on(@executor, &task) if after

    Concurrent::Promises.future_on(@executor, &task)
  end
end
