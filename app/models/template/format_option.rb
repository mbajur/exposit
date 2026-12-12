# Definition of one option of a template format (see Template::OptionTag): what an exhibit
# using the format can set, and the value used when it doesn't.
Template::FormatOption = Data.define(:name, :type, :label, :default, :values) do
  # Whether `value` (stored, or submitted by the form) is acceptable: enums only take one of
  # their values, bools true/false ("1"/"0" from checkboxes), text any string.
  def valid?(value)
    case type
    when :enum then values.include?(value)
    when :bool then self.class::BOOLEANS.key?(value)
    else !value.nil?
    end
  end

  # `value` as stored: bools become true/false, text a string. Expects a valid? value.
  def cast(value)
    case type
    when :bool then self.class::BOOLEANS.fetch(value)
    when :enum then value
    else value.to_s
    end
  end

  # The value to use for `value`, falling back to the default when it's missing or invalid.
  def resolve(value)
    valid?(value) ? cast(value) : default
  end

  def invalid_message
    case type
    when :enum then "#{label} must be one of: #{values.join(', ')}"
    when :bool then "#{label} must be true or false"
    else "#{label} is invalid"
    end
  end
end

# Accepted bool values (stored true/false, "1"/"0" from checkboxes) and what they mean.
Template::FormatOption::BOOLEANS = { true => true, false => false, "true" => true, "false" => false, "1" => true, "0" => false }.freeze
