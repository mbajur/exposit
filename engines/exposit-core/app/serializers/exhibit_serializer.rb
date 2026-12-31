class ExhibitSerializer < NodeSerializer
  def to_h
    super.merge(
      **blocks,
      "format" => node.format_key,
      "password_protected" => node.password.present?
    )
  end
end
