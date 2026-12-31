# A block of rich text.
class Text < Exposit::Record
  belongs_to :site, default: -> { Current.site }

  include Blockable

  has_rich_text :body

  validates :body, presence: true

  def to_liquid
    TextSerializer.new(self).to_h
  end
end
