class ItemMedium < Exposit::Record
  belongs_to :media
  belongs_to :item, polymorphic: true, counter_cache: :media_count

  positioned on: :item

  validates :media_id, uniqueness: { scope: [ :item_type, :item_id ] }
  validate :media_and_item_in_same_site

  private
    def media_and_item_in_same_site
      errors.add(:media, "must belong to the same site") if media && item && media.site_id != item.site_id
    end
end
