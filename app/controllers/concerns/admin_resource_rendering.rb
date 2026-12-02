# frozen_string_literal: true

module AdminResourceRendering
  private

  def admin_event_targets
    @event_page.targets
  end

  def apply_pagination
    super
    @records = AdminResourcePage.start(scope: @records).records
  end

  def render_to_body(...)
    return super unless @resource
    prepare_record if @record && %w[show edit update new create].include?(action_name)
    @event_page = AdminEventPage.start(events: @records || Array(@record)) if @resource.model_class < Events::Tags
    return super unless %w[edit update new create].include?(action_name)

    Current.set(admin_form_options: AdminFormOptions.new(@resource)) { super }
  end

  def prepare_record
    associations = @resource.includes + @resource.single_includes
    AdminResourcePage::Detail.start(record: @record, associations:).record if associations.any?
  end
end
