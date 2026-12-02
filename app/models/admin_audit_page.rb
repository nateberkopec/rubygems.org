# frozen_string_literal: true

class AdminAuditPage < ViewGraph
  Snapshot = Data.define(:resource_class, :record, :before, :after)

  fetch :snapshots do |audit:|
    User.unscoped do
      entries = audit.audited_changes["records"] || {}
      groups = entries.keys.map { |gid| GlobalID.parse(gid) }.group_by { |gid| [gid.app, gid.model_class] }
      groups.each_with_object({}) do |((_app, model), ids), result|
        resource = Avo.resource_manager.get_resource_by_model_class(model)
        unless resource
          Rails.logger.info "No avo resource class for #{model} found"
          ids.each { |id| result[id.to_s] = nil }
          next
        end

        records = GlobalID::Locator.locate_many(ids, ignore_missing: true).index_by { |r| r.id.to_s }
        snapshots = ids.map do |id|
          changes, unchanged = entries.fetch(id.to_s).values_at("changes", "unchanged")
          before = model.new(**unchanged, **changes.transform_values(&:first))
          after = model.new(**unchanged, **changes.transform_values(&:last))
          result[id.to_s] = Snapshot.new(resource, records.fetch(id.model_id) { model.new(id: id.model_id) }, before, after)
        end
        rows = snapshots.flat_map { |s| [s.record, s.before, s.after] }
        ActiveRecord::Associations::Preloader.new(records: rows, associations: resource.includes).call
      end
    end
  end

  fetch :targets, after: :snapshots do |snapshots, **|
    AdminEventPage.targets_for(snapshots.values.compact.flat_map { |s| [s.record, s.before, s.after] })
  end
end
