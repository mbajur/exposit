# `{% format "gallery" %}…{% endformat %}` defines a named exhibit format inside a template's
# layout. In the layout itself it outputs nothing; the body of the format picked for an
# exhibit is rendered separately and passed to the layout as `{{ content }}`
# (see Template#render). Formats must be defined at the top level of the layout, so which
# formats exist never depends on data at render time.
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

  # Definitions render nothing where they appear.
  def render_to_output_buffer(_context, output)
    output
  end

  # The format's body, rendered with the given context (inherited Liquid::Block#render).
  alias_method :render_body, :render

  # Options declared directly in the body ({% option_text %}, {% option_enum %}), in order.
  # (Not named `options`: Liquid::Tag already aliases that to parse_context.)
  def option_definitions
    nodelist.grep(Template::OptionTag).map(&:definition)
  end

  # Option name => value to render with: the given values resolved against the definitions
  # (invalid or missing ones fall back to defaults); undeclared names are dropped.
  def option_values(given = {})
    given = given.to_h.stringify_keys
    option_definitions.to_h { |option| [ option.name, option.resolve(given[option.name]) ] }
  end
end
