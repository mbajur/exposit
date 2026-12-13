class ItemMedium < Exposit::Record
  belongs_to :media
  belongs_to :item, polymorphic: true, counter_cache: :media_count

  positioned on: :item

  validates :media_id, uniqueness: { scope: [ :item_type, :item_id ] }
end
