# Needs a blocks_count column.
module HasBlocks
  extend ActiveSupport::Concern

  included do
    has_many :blocks, -> { order(:position, :id) }, foreign_key: :node_id, inverse_of: :node, dependent: :destroy, counter_cache: :blocks_count
    has_many :media, through: :blocks, source: :blockable, source_type: "Media"
  end

  class_methods do
    def has_blocks? = true
  end
end
