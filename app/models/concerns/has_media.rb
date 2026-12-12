# Include in any model that holds an ordered list of media.
module HasMedia
  extend ActiveSupport::Concern

  included do
    has_many :item_media, -> { order(:position, :id) }, as: :item, dependent: :destroy
    has_many :media, through: :item_media
  end
end
