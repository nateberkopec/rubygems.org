# frozen_string_literal: true

class Avo::Fields::GlobalIdField < Avo::Fields::BelongsToField
  include SemanticLogger::Loggable

  delegate(*%i[values_for_type custom?], to: :@nil)

  def value
    gid = super
    Avo::Current.view_context.admin_event_targets.fetch(gid.to_s) if gid
  end

  def view_component_name = "BelongsToField"

  def is_polymorphic? = true # rubocop:disable Naming/PredicatePrefix
end
