class TextSerializer
  def initialize(text)
    @text = text
  end

  def to_h
    { "id" => text.id, "body" => text.body.to_s, "body_text" => text.body.to_plain_text }
  end

  private
    attr_reader :text
end
