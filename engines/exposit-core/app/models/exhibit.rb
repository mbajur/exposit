class Exhibit < Node
  include HasBlocks

  normalizes :format_key, with: ->(key) { key.strip.presence }

  def to_liquid
    super.merge(
      "password_protected" => password.present?,
      "format" => format_key
    ).merge(blocks_to_liquid)
  end

  def can_have_children?
    true
  end
end
