# frozen_string_literal: true

module LetterInboxRendering
  def index
    @letters = LetterInboxPage::Index.start.letters
  end

  def show
    @letter = LetterInboxPage::Message.start(letter: @letter, id: @letter.id, style: params[:style])
    super
  end

  def attachment
    filename = params[:file]
    file = LetterInboxPage::Attachment.start(letter: @letter, filename:).file
    return render plain: "Attachment not found!", status: :not_found if file.blank?
    send_file(file, filename:, disposition: "inline")
  end
end
