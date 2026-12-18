# A block of rich text.
class Text < Exposit::Record
  belongs_to :site, default: -> { Current.site }

  include Blockable

  has_rich_text :body

  validates :body, presence: true

  def to_liquid
    { "id" => id, "body" => body.to_s, "body_text" => body.to_plain_text }
  end
end
