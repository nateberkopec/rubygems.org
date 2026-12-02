# frozen_string_literal: true

module BlazerPage
  class Directory < ViewGraph
    fetch :queries do |user:, filter:, limit:|
      scope = Blazer::Query.named.select(:id, :name, :statement, :creator_id).includes(:creator)
      rows = if user && filter == "mine"
               scope.where(creator_id: user.id).reorder(updated_at: :desc)
             elsif user && filter == "viewed" && Blazer.audit
               ids = Blazer::Audit.where(user_id: user.id).order(created_at: :desc).limit(500).pluck(:query_id).uniq
               scope.active.where(id: ids).index_by(&:id).values_at(*ids).compact
             else
               scope.active.order(:name).limit(limit)
             end.to_a
      visible = rows.reject { |row| row.name.start_with?("#") && row.creator&.id != user&.id }
      listings = visible.map { |row| BlazerPage.listing(row, user).merge(vars: row.variables.join(", "), to_param: row.to_param) }
      [listings, limit && rows.size >= limit]
    end
  end

  class Home < Directory
    fetch :dashboards do |user:, filter:, **|
      next [] if filter
      Blazer::Dashboard.includes(:creator).order(:name).map { |row| BlazerPage.listing(row, user).merge(to_param: row.to_param, dashboard: true) }
    end
  end

  def self.listing(row, user)
    { id: row.id, name: row.name, creator: user && row.creator == user ? "You" : row.creator&.public_send(Blazer.user_name) }
  end

  class Schema < ViewGraph
    fetch(:rows, connection: false) { |source:| source.schema }
  end

  class Tables < ViewGraph
    fetch(:rows, connection: false) { |source:| source.tables }
  end

  class QueryForm < ViewGraph
    fetch(:dashboards_count) { |query:| query.dashboards.count }
    fetch(:checks_count) { |query:| query.checks.count }
  end

  def self.query_options
    Blazer::Query.active.named.order(:name).pluck(:id, :name).map { |id, name| { text: name, value: id } }
  end

  class Choices < ViewGraph
    fetch(:options) { BlazerPage.query_options }
  end

  class Dashboard < ViewGraph
    fetch(:saved_queries) { |dashboard:| dashboard.dashboard_queries.order(:position).preload(:query).map(&:query) }
  end

  class DashboardForm < Dashboard
    fetch(:options) { BlazerPage.query_options }
  end

  class Result < ViewGraph
    fetch(:checks) { |scope:| scope.to_a }
  end

  class Checks < ViewGraph
    fetch :rows do |search:|
      states = [nil, "disabled", "error", "timed out", "failing", "passing"]
      rows = Blazer::Check.joins(:query).includes(:query).order("blazer_queries.name, blazer_checks.id").sort_by { |check| states.index(check.state) || 99 }
      if search
        rows.select! do |check|
          recipients = Blazer.notifiers.flat_map { |notifier| notifier.notify_list(check) }
          "#{check.query.name} #{recipients.join(', ')}".downcase.include?(search)
        end
      end
      rows
    end
  end
end
