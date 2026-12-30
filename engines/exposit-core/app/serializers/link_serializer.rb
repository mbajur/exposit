class LinkSerializer < NodeSerializer
  def to_h
    super.merge(
      **blocks,
      "format" => node.format_key,
      "url" => node.url,
      "password_protected" => node.password.present?
    )
  end
end
