# frozen_string_literal: true

PageSlice = Data.define(:records, :current_page, :limit_value, :total_count, :model_name) do
  include Enumerable

  delegate :each, :size, :empty?, to: :records

  def self.from(scope, &block)
    records = scope.to_a
    records.map!(&block) if block
    records.freeze
    new(records, scope.current_page, scope.limit_value, scope.total_count, scope.model.model_name)
  end

  def total_pages = total_count.ceildiv(limit_value)
  def offset_value = (current_page - 1) * limit_value
  def out_of_range? = current_page > total_pages

  def entry_name(count:)
    model_name.human(count:, default: count == 1 ? model_name.human : model_name.human.pluralize)
  end
end
