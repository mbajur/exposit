# Validates that an attribute is a syntactically valid Liquid template:
#
#   validates :layout, liquid: true
#   validates :layout, liquid: { environment: SOME_LIQUID_ENVIRONMENT } # custom tags/filters
class LiquidValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, value)
    Liquid::Template.parse(value.to_s, environment: options.fetch(:environment, Liquid::Environment.default), error_mode: :strict)
  rescue Liquid::SyntaxError => e
    record.errors.add(attribute, :invalid_liquid, message: "is not valid Liquid: #{e.message.delete_prefix('Liquid syntax error: ')}")
  end
end
