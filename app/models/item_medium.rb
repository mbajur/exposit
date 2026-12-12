# Join between a Media file and anything that displays media (an Exhibit for now),
# ordered by position within that item.
class ItemMedium < ApplicationRecord
  belongs_to :media
  belongs_to :item, polymorphic: true

  # 1-based, gap-free positions per item (item_type + item_id). Accepts integers,
  # :first/:last and relative moves like `position: { after: other_item_medium }`.
  positioned on: :item

  validates :media_id, uniqueness: { scope: [ :item_type, :item_id ] }
end
