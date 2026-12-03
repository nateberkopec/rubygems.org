# frozen_string_literal: true

module AdminResourceRendering
  private

  def admin_event_targets
    @event_page.targets
  end

  def admin_attestation_validity
    @attestation_page.validity
  end

  def apply_pagination
    super
    @records = AdminResourcePage.start(scope: @records).records
  end

  def render_to_body(...)
    return super unless @resource
    form = is_a?(Avo::ResourcesController) && %w[edit update new create].include?(action_name)
    prepare_record if @record && (form || action_name == "show")
    prepare_display_fields
    return super unless form

    Current.set(admin_form_options: AdminFormOptions.new(@resource)) { super }
  end

  def prepare_display_fields
    records = @records || Array(@record)
    if @resource.model_class < Events::Tags
      @event_page = AdminEventPage.start(events: records)
    elsif @resource.model_class == Attestation && %w[index show].include?(action_name)
      @attestation_page = AdminResourcePage::Attestations.start(records:)
    end
  end

  def prepare_record
    associations = @resource.includes + @resource.single_includes
    AdminResourcePage::Detail.start(record: @record, associations:).record if associations.any?
  end
end
