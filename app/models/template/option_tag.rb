require "strscan"

# Base for option definitions inside a {% format %} block. Arguments follow Liquid's
# conventions: comma-separated string literals, then `key: "value"` keyword arguments.
#
#   {% option_text "caption" %}
#   {% option_text "caption", default: "Hello", label: "Caption" %}
#   {% option_enum "image_size", "sm", "lg" %}                   (default: first value)
#   {% option_enum "image_size", "sm", "lg", default: "lg", label: "Image size" %}
#   {% option_bool "show_captions", default: "true" %}           (default: "false")
#
# Values are static (string literals only), since they describe the form, not the page.
# Options render nothing; in the format they're available as `{{ options.image_size }}`.
class Template::OptionTag < Liquid::Tag
  NAME = /\A[a-z_][a-z0-9_]*\z/i # usable as `options.<name>` in Liquid
  KEYWORDS = %w[ label default ].freeze

  attr_reader :definition

  def initialize(tag_name, markup, parse_context)
    super
    args, kwargs = parse_arguments(markup)
    name = args.shift or syntax_error("needs a name")
    syntax_error(%(name "#{name}" must contain only letters, digits and underscores, not starting with a digit)) unless NAME.match?(name)
    (kwargs.keys - KEYWORDS).each { |key| syntax_error(%(unknown argument "#{key}" (allowed: #{KEYWORDS.join(', ')}))) }
    @definition = build_definition(name, args, kwargs)
  end

  def render_to_output_buffer(_context, output)
    output
  end

  private
    def build_definition(name, args, kwargs)
      raise NotImplementedError
    end

    def syntax_error(message)
      raise Liquid::SyntaxError, "#{tag_name}: #{message}"
    end

    # `"a", "b", key: "c"` => [["a", "b"], {"key" => "c"}]
    def parse_arguments(markup)
      scanner = StringScanner.new(markup.strip)
      args = []
      kwargs = {}

      until scanner.eos?
        if (key = scanner.scan(/(\w+)\s*:\s*/) && scanner[1])
          value = scanner.scan(Liquid::QuotedString) or syntax_error(%(value of "#{key}" must be a quoted string))
          syntax_error(%(duplicate argument "#{key}")) if kwargs.key?(key)
          kwargs[key] = value[1..-2]
        elsif (value = scanner.scan(Liquid::QuotedString))
          syntax_error("positional values must come before keyword arguments") if kwargs.any?
          args << value[1..-2]
        else
          syntax_error(%(expected a quoted string or key: "value" at "#{scanner.rest}"))
        end

        scanner.skip(/\s*/)
        break if scanner.eos?
        scanner.skip(/,\s*/) or syntax_error(%(expected "," at "#{scanner.rest}"))
        syntax_error("trailing comma") if scanner.eos?
      end

      [ args, kwargs ]
    end
end
