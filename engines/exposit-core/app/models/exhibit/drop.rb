class Exhibit::Drop < Node::Drop
  self.type_fields = %w[ blocks blocks_count format password_protected ]
end
