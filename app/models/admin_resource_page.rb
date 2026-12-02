# frozen_string_literal: true

class AdminResourcePage < ViewGraph
  fetch :records do |scope:|
    User.unscoped { scope.to_a }
  end

  class Versions < ViewGraph
    fetch(:versions) { |record:| record.versions.indexed.pluck(:number, :id) }
  end

  class Selection < ViewGraph
    fetch(:count) { |query:| query.count }
  end

  class Detail < ViewGraph
    fetch :record do |record:, associations:|
      User.unscoped { ActiveRecord::Associations::Preloader.new(records: [record], associations:).call }
      record
    end
  end
end
