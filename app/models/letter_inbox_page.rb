# frozen_string_literal: true

module LetterInboxPage
  Row = Data.define(:to_param, :default_style, :headers)

  class Index < ViewGraph
    fetch :letters, connection: false do
      LetterOpenerWeb::Letter.search.map { |letter| Row.new(letter.to_param, letter.default_style, letter.headers) }
    end
  end

  class Message < ViewGraph
    input :id
    fetch(:body, connection: false) { |letter:, style:, **| style == "plain" ? letter.plain_text : letter.rich_text }
    alias plain_text body
    alias rich_text body
  end

  class Attachment < ViewGraph
    fetch(:file, connection: false) { |letter:, filename:| letter.attachments[filename] }
  end
end
