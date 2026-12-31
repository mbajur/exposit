# The content is under a key named after its type: "media" or "text".
class BlockSerializer
  def initialize(block)
    @block = block
  end

  def to_h
    {
      "id" => block.id,
      "type" => block.blockable_name,
      "position" => block.position,
      block.blockable_name => block.blockable.to_liquid
    }
  end

  private
    attr_reader :block
end
