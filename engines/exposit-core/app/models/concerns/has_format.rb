# Rendered on the front through one of the active template's formats, with per-node format options.
# Needs format_key and format_options columns.
module HasFormat
  extend ActiveSupport::Concern

  included do
    normalizes :format_key, with: ->(key) { key.strip.presence }
  end

  class_methods do
    def has_format? = true
  end

  def to_liquid
    super.merge("format" => format_key)
  end
end
