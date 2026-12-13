class Exhibit < Node
  include HasMedia

  normalizes :format_key, with: ->(key) { key.strip.presence }

  def to_liquid
    super.merge(
      "password_protected" => password.present?,
      "format" => format_key,
      "media" => media.map(&:to_liquid),
      "media_count" => media_count
    )
  end

  def can_have_children?
    true
  end
end
