# frozen_string_literal: true

class AdminEventPage < ViewGraph
  fetch(:targets) { |events:| targets_for(events) }

  def self.targets_for(events)
    gids = events.flat_map { |event| target_ids(event) }.uniq
    gids.group_by(&:app).each_value.with_object({}) do |group, result|
      records = GlobalID::Locator.locate_many(group, ignore_missing: true).index_by { |r| [r.class.base_class, r.id.to_s] }
      group.each { |gid| result[gid.to_s] = records[[gid.model_class.base_class, gid.model_id]] }
    end
  end

  def self.target_ids(event)
    return [] unless event.is_a?(Events::Tags) && event.additional_type && event.additional
    event.additional_type.attribute_types.filter_map do |name, type|
      event.additional[name] if type.is_a?(Types::GlobalId)
    end
  end
end
