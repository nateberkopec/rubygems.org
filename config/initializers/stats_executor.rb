# frozen_string_literal: true

Rails.application.config.x.stats_executor =
  if ENV["STATS_GRAPH_ASYNC"] == "1"
    Concurrent::ThreadPoolExecutor.new(min_threads: 0, max_threads: 2, max_queue: 16, fallback_policy: :caller_runs)
  else
    Concurrent::ImmediateExecutor.new
  end
