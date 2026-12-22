# {% format "gallery" %}…{% endformat %}. Renders nothing in place; Template#render renders
# the picked format's body into the layout's {{ content }}.
class Template::FormatTag < Liquid::Block
  SYNTAX = /\A\s*(#{Liquid::QuotedString})\s*\z/o

  attr_reader :key

  def initialize(tag_name, markup, parse_context)
    super
    match = SYNTAX.match(markup) or raise Liquid::SyntaxError, %(Syntax error in 'format' - Valid syntax: format "name")
    @key = match[1][1..-2].strip
    raise Liquid::SyntaxError, "format name can't be blank" if @key.empty?
    raise Liquid::SyntaxError, %(format "#{@key}" must be at the top level, not inside another tag) if parse_context.depth.positive?
  end

  def render_to_output_buffer(_context, output)
    output
  end

  alias_method :render_body, :render

  # Not `options`: Liquid::Tag already uses that name.
  def option_definitions
    nodelist.grep(Template::OptionTag).map(&:definition)
  end

  def option_values(given = {})
    given = given.to_h.stringify_keys
    option_definitions.to_h { |option| [ option.name, option.resolve(given[option.name]) ] }
  end

  # The same values as templates see them.
  def options_to_liquid(given = {})
    values = option_values(given)
    option_definitions.to_h { |option| [ option.name, option.value_to_liquid(values[option.name]) ] }
  end
end
