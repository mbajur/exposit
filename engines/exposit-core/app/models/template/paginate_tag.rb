# {% paginate page.blocks by 24 %}…{% endpaginate %}, like Shopify's tag: inside it page.blocks holds only the
# blocks of the current page (?page=2), and `paginate` describes the pages (Template::Pagination).
#
# Works on the blocks and children of a node, of which only the page's blocks are then loaded, and on any
# array in a variable, such as nodes or an assigned one.
class Template::PaginateTag < Liquid::Block
  SYNTAX_ERROR = "Syntax error in 'paginate' - Valid syntax: paginate page.blocks by 24"
  VARIABLE = /\A[\w-]+\z/
  FIELD = /\A(.+)\.([\w-]+)\z/

  def initialize(tag_name, markup, parse_context)
    super
    parse_markup(parse_context.new_parser(markup))
  rescue Liquid::SyntaxError
    raise Liquid::SyntaxError, SYNTAX_ERROR
  end

  def render_to_output_buffer(context, output)
    source = @owner ? context.evaluate(@owner) : context.evaluate(@variable)
    pagination = Template::Pagination.new(
      items: count_items(source),
      page_size: context.evaluate(@page_size),
      window_size: context.evaluate(@window_size),
      page: context.registers[:page],
      url: context.registers[:url]
    )

    with_page_of(source, pagination, context) do
      context["paginate"] = pagination.to_h
      super
    end
    output
  end

  private
    # window_size isn't in Shopify's documentation, but in many themes.
    def parse_markup(parser)
      raise Liquid::SyntaxError unless parser.look(:id)
      @name = parser.expression

      case @name
      when VARIABLE then @variable = parse_expression(@name, safe: true)
      when FIELD then @owner, @field = parse_expression($1, safe: true), $2
      else raise Liquid::SyntaxError
      end

      @page_size = parse_expression(parser.expression, safe: true) if parser.id?("by")
      parser.consume?(:comma) if parser.look(:id, 1)
      if parser.id?("window_size")
        parser.consume(:colon)
        @window_size = parse_expression(parser.expression, safe: true)
      end
      parser.consume(:end_of_string)
    end

    def count_items(source)
      count = if @owner
        source.count_of(@field) if source.is_a?(Node::Drop)
      elsif source.is_a?(Array)
        source.size
      end
      count or raise Liquid::ArgumentError, "Array '#{@name}' is not paginateable."
    end

    def with_page_of(source, pagination, context, &block)
      offset, limit = pagination.current_offset, pagination.page_size

      if @owner
        source.with_slice_of(@field, offset, limit) { context.stack(&block) }
      else
        context.stack(@name => source.slice(offset, limit), &block)
      end
    end
end
