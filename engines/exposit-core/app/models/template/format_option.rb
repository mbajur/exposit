Template::FormatOption = Data.define(:name, :type, :label, :default, :values) do
  def valid?(value)
    case type
    when :enum then values.include?(value)
    when :bool then self.class::BOOLEANS.key?(value)
    else !value.nil?
    end
  end

  def cast(value)
    case type
    when :bool then self.class::BOOLEANS.fetch(value)
    when :enum then value
    else value.to_s
    end
  end

  def resolve(value)
    valid?(value) ? cast(value) : default
  end

  # Rich text is stored as the editor's HTML; Action Text sanitizes it on output, like a Text block's body.
  # Empty stays "", without the wrapper, so templates can check for blank.
  def value_to_liquid(value)
    return value unless type == :rich_text

    content = ActionText::Content.new(value)
    content.blank? ? "" : content.to_s
  end

  def invalid_message
    case type
    when :enum then "#{label} must be one of: #{values.join(', ')}"
    when :bool then "#{label} must be true or false"
    else "#{label} is invalid"
    end
  end
end

Template::FormatOption::BOOLEANS = { true => true, false => false, "true" => true, "false" => false, "1" => true, "0" => false }.freeze
