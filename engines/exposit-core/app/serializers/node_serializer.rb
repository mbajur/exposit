# What templates get for a node. Each node type has a subclass, which adds the type's own fields.
class NodeSerializer
  def initialize(node)
    @node = node
  end

  def to_h
    {
      "id" => node.id,
      "type" => node.type.underscore,
      "title" => node.title,
      "slug" => node.slug,
      "path" => node.path,
      "parent_id" => node.parent_id,
      "position" => node.position,
      "published" => node.published?,
      "hide_from_index" => node.hide_from_index?,
      "description" => node.description.to_s,
      "description_text" => node.description.to_plain_text,
      "custom_data" => node.custom_data.to_h.slice(*node.custom_data_attributes.map(&:to_s)),
      "created_at" => node.created_at&.iso8601,
      "updated_at" => node.updated_at&.iso8601
    }
  end

  private
    attr_reader :node

    # For the types that include HasBlocks.
    def blocks
      { "blocks" => node.blocks.map(&:to_liquid), "blocks_count" => node.blocks.size }
    end
end
