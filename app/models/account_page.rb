# frozen_string_literal: true

class AccountPage < ViewGraph
  input :user
  fetch(:member?) { |user:, **| user.memberships.exists? }

  class Lookup < self
    fetch(:record) { |scope:, id:, **| scope.strict_loading.find(id) }
  end

  class Detail < self
    input :record
  end

  class Form < self
    input :form
  end

  class Collection < self
    fetch(:records) { |scope:, **| PageSlice.from(scope.strict_loading.readonly) }
  end
end
