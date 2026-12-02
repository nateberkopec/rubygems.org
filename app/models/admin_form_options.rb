# frozen_string_literal: true

class AdminFormOptions
  class Choices < ViewGraph
    fetch(:records) { |scope:| User.unscoped { scope.to_a } }
  end

  class RoleSuggestions < ViewGraph
    fetch(:gems) { Rubygem.limit(10).pluck(:name).map { |name| { value: name, label: name } } }
  end

  def initialize(resource)
    @choices = {}
    resource.get_fields.grep(Avo::Fields::BelongsToField).reject(&:is_searchable?).each do |field|
      (field.is_polymorphic? ? field.types : [nil]).each do |type|
        target = type ? Avo.resource_manager.get_resource_by_model_class(type) : field.target_resource
        scope = target.query_scope
        scope = Avo::ExecutionContext.new(target: field.attach_scope, query: scope, parent: field.get_record).handle if field.attach_scope
        @choices[[field.id, type]] = Choices.start(scope: scope.limit(Avo.configuration.associations_lookup_list_limit))
      end
    end
    @suggestions = RoleSuggestions.start if resource.is_a?(Avo::Resources::OIDCApiKeyRole)
  end

  attr_reader :suggestions

  def records(field, type)
    @choices.fetch([field.id, type]).records
  end

  module Field
    def values_for_type(model = nil)
      return super unless Current.admin_form_options

      target = model ? Avo.resource_manager.get_resource_by_model_class(model) : target_resource
      rows = Current.admin_form_options.records(self, model)
      options = rows.map { |row| [target.new(record: row).record_title, row.to_param] }
      options << t("avo.more_records_available") if rows.size == Avo.configuration.associations_lookup_list_limit
      options
    end
  end
end
