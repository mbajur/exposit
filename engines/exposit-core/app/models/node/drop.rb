# What templates get for a node. Each node type has a subclass, which adds the type's own fields.
# Whatever takes a query or rendering is only worked out when a template uses it.
class Node::Drop < Liquid::Drop
  COMMON_FIELDS = %w[
    id type title slug path parent_id position published hide_from_index description description_text
    custom_data created_at updated_at
  ].freeze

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
  def children
    @children ||= tree.children_of(node.id)
  end

  def children_count = children.size

  # For the types that include HasBlocks.
  def blocks
    @blocks ||= node_with(:blocks).blocks.map(&:to_liquid)
  end

  def blocks_count = node.blocks_count

  # For the types that include HasFormat.
  def format             = node.format_key
  def password_protected = node.password.present?

  def to_h
    self.class.fields.index_with { public_send(_1) }
  end

  def as_json(...)
    to_h.as_json(...)
  end

  private
    attr_reader :node, :tree

    def node_with(content)
      tree.load(content, node)
      node
    end
end
