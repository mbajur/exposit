class Link::Drop < Node::Drop
  self.type_fields = %w[ blocks blocks_count format url password_protected ]

  def url = node.url
end
