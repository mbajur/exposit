class Link::Drop < Node::Drop
  self.type_fields = %w[ blocks blocks_count cover format url password_protected ]

  def url = node.url
end
