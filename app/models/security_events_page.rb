# frozen_string_literal: true

class SecurityEventsPage < ViewGraph
  fetch :events do |user:, number:|
    PageSlice.from(user.events.order(id: :desc).page(number).per(50).preload(:geoip_info).strict_loading.readonly)
  end

  class ForGem < GemSidebar::Full
    fetch :events do |rubygem:, number:, **|
      PageSlice.from(rubygem.events.order(id: :desc).page(number).per(50).preload(:geoip_info, :rubygem).strict_loading.readonly)
    end

    fetch(:event_links, after: :events) { |events, **| SecurityEventLinks.for(events) }
  end
end
