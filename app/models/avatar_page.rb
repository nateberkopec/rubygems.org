# frozen_string_literal: true

class AvatarPage < ViewGraph
  fetch :image, connection: false do |client:, url:|
    client.get(url, nil, { "Accept" => "image/png", "Connection" => "close", "User-Agent" => "RubyGems.org avatar proxy" })
  end
end
