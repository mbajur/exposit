# A piece of a node's content, in order. What it holds is its blockable: a Media or a Text.
class Block < Exposit::Record
  TYPES = %w[ Media Text ].freeze

  belongs_to :node, counter_cache: true
  delegated_type :blockable, types: TYPES, dependent: :destroy, autosave: true

  positioned on: :node

  before_validation -> { blockable.site ||= node.site }, if: -> { node && blockable }
  validate :blockable_in_same_site

  # At most `limit` blocks of each node, in order, with one query for all the nodes.
  def self.first_of_each(nodes, limit)
    numbered = where(node: nodes).select(:id, "ROW_NUMBER() OVER (PARTITION BY node_id ORDER BY position, id) AS number")
    where(id: unscoped.from(numbered, :blocks).where("number <= ?", limit).select(:id)).order(:position, :id)
  end

  # The first photo of each node that has one, in the usual order, with one query for all the nodes.
  def self.first_photo_of_each(nodes)
    images = Media.images.where("media.id = blocks.blockable_id")
    first_photo = media.where(images.arel.exists).where("blocks.node_id = nodes.id").order(:position, :id).limit(1)
    where(id: Node.where(id: nodes).select(first_photo.select(:id).arel))
  end

  # Loads the blocks' content and whatever each content type needs to render. Returns the blocks.
  def self.preload_contents(blocks)
    blocks = blocks.to_a
    ActiveRecord::Associations::Preloader.new(records: blocks, associations: :blockable).call
    media = blocks.select(&:media?).map(&:media)
    ActiveRecord::Associations::Preloader.new(records: media, associations: [ :rich_text_description, { file_attachment: :blob } ]).call
    texts = blocks.select(&:text?).map(&:text)
    ActiveRecord::Associations::Preloader.new(records: texts, associations: :rich_text_body).call
    blocks
  end

  def photo?
    media? && media.image?
  end

  def to_liquid
    BlockSerializer.new(self).to_h
  end

  private
    def blockable_in_same_site
      if node && blockable && blockable.site_id != node.site_id
        errors.add(:blockable, "must belong to the same site as the page")
      end
    end
end
