# frozen_string_literal: true

class Avo::ReadOnlyHasOneComponent < Avo::Fields::HasOneField::ShowComponent
  def can_attach? = false
  def can_see_the_create_button? = false
end
