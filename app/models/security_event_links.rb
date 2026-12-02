# frozen_string_literal: true

class SecurityEventLinks
  FIELDS = { User => %i[actor_gid owner_gid], Version => [:version_gid], Organization => [:organization_gid] }.freeze

  def self.for(events)
    details = events.filter_map { |event| event.additional if event.additional_type }
    FIELDS.to_h do |model, fields|
      gids = details.flat_map { |detail| fields.filter_map { |field| detail[field] if detail.has_attribute?(field) } }.uniq
      records = GlobalID::Locator.locate_many(gids, only: model, ignore_missing: true, includes: (:rubygem if model == Version))
      [model, records.index_by { |record| record.id.to_s }.freeze]
    end.freeze
  end
end
