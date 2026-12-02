# frozen_string_literal: true

module AdminActionRendering
  private

  def render_to_body(...)
    return super unless action_name == "show" && @action

    AdminResourcePage::Detail.start(record: @record, associations: @resource.includes).record if @record && @resource.includes.any?
    Current.set(admin_action_page: action_page) { super }
  end

  def action_page
    case @action
    when Avo::Actions::YankRubygem
      return AdminResourcePage::Versions.start(record: @record) if @record
    when Avo::Actions::DeleteUser
      return if @record
    else
      return
    end
    AdminResourcePage::Selection.start(query: @query) if @query
  end
end
