# What templates get for a node. Each node type has a subclass, which adds the type's own fields.
# Whatever takes a query or rendering is only worked out when a template uses it.
class Node::Drop < Liquid::Drop
  COMMON_FIELDS = %w[
    id type title slug path parent_id position published hide_from_index description description_text
    custom_data created_at updated_at
  ].freeze

  # How many blocks a template gets without the paginate tag, as in Shopify.
  BLOCKS_LIMIT = 50

  class_attribute :type_fields, instance_accessor: false, default: []

  def self.fields
    COMMON_FIELDS + type_fields + %w[ children children_count ]
  end

  # Liquid would otherwise let templates call every public method, such as to_h.
  def self.invokable_methods
    @invokable_methods ||= fields.to_set
  end

  def initialize(node, tree)
    @node = node
    @tree = tree
    @slices = {}
  end

  def id              = node.id
  def type            = node.type.underscore
  def title           = node.title
  def slug            = node.slug
  def path            = node.path
  def parent_id       = node.parent_id
  def position        = node.position
  def published       = node.published?
  def hide_from_index = node.hide_from_index?
  def created_at      = node.created_at&.iso8601
  def updated_at      = node.updated_at&.iso8601

  def description
    @description ||= node_with(:description).description.to_s
  end

  def description_text
    @description_text ||= node_with(:description).description.to_plain_text
  end

  def custom_data
    @custom_data ||= node.custom_data.to_h.slice(*node.custom_data_attributes.map(&:to_s))
  end

  # Published ones only, and so is their count.
  def children       = @slices["children"] || all_children
  def children_count = all_children.size

  # For the types that include HasBlocks. The count is of all the blocks.
  def blocks       = @slices["blocks"] || first_blocks
  def blocks_count = node.blocks_count

  # The first photo of all the blocks, also inside the paginate tag. Nil if there is none.
  def cover = tree.cover_of(node)

  # For the types that include HasFormat.
  def format             = node.format_key
  def password_protected = node.password.present?

  # For the paginate tag, which can page through the blocks and children. Nil for any other field.
  def count_of(field)
    case field
    when "blocks" then tree.all_blocks_loaded?(node) ? first_blocks.size : node.blocks.count
    when "children" then children_count
    end
  end

  # The field holds only this part of its items while the block runs.
  def with_slice_of(field, offset, limit)
    before = @slices[field]
    @slices[field] = field == "blocks" ? blocks_slice(offset, limit) : all_children.slice(offset, limit)
    yield
  ensure
    @slices[field] = before
  end

  def to_h
    self.class.fields.index_with { public_send(_1) }
  end

  def as_json(...)
    to_h.as_json(...)
  end

  private
    attr_reader :node, :tree

    def all_children
      @children ||= tree.children_of(node.id)
    end

    def first_blocks
      @first_blocks ||= tree.first_blocks_of(node).map(&:to_liquid)
    end

    # Reads only these from the database, unless they are among those loaded already.
    def blocks_slice(offset, limit)
      if tree.all_blocks_loaded?(node) || (tree.loaded?(:blocks, node) && offset + limit <= BLOCKS_LIMIT)
        first_blocks.slice(offset, limit)
      else
        blocks = Block.preload_contents(node.blocks.offset(offset).limit(limit))
        tree.remember_first_photo(node, blocks) if offset.zero?
        blocks.map(&:to_liquid)
      end
    end

    def node_with(content)
      tree.load(content, node)
      node
    end
end
