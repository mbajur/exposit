# Needs a media_count column.
module HasMedia
  extend ActiveSupport::Concern

  included do
    has_many :item_media, -> { order(:position, :id) }, as: :item, dependent: :destroy, counter_cache: :media_count
    has_many :media, through: :item_media
  end
end
