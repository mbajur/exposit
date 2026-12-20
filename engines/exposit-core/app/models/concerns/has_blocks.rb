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

  def to_liquid
    super.merge(blocks_to_liquid)
  end

  def blocks_to_liquid
    {
      "blocks" => blocks.map(&:to_liquid),
      "media" => blocks.select(&:media?).map { _1.media.to_liquid },
      "media_count" => blocks.count(&:media?)
    }
  end
end
