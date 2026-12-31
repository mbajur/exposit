# The `paginate` object of the paginate tag, with the same fields as Shopify's.
class Template::Pagination
  PARAM = "page"
  PAGE_SIZES = 1..250
  DEFAULT_PAGE_SIZE = 20
  DEFAULT_WINDOW_SIZE = 3

  attr_reader :items, :page_size, :current_page

  # page is whatever the address has, and url the page's own, without the page parameter.
  def initialize(items:, page_size: nil, page: nil, url: nil, window_size: nil)
    @items = items
    @page_size = (positive_integer(page_size) || DEFAULT_PAGE_SIZE).clamp(PAGE_SIZES)
    @window_size = positive_integer(window_size) || DEFAULT_WINDOW_SIZE
    @current_page = (positive_integer(page) || 1).clamp(1, [ pages, 1 ].max)
    @url = url.to_s
  end

  def pages = items.ceildiv(page_size)
  def current_offset = (current_page - 1) * page_size

  def to_h
    {
      "current_offset" => current_offset,
      "current_page" => current_page,
      "items" => items,
      "page_param" => PARAM,
      "page_size" => page_size,
      "pages" => pages,
      "parts" => parts,
      "previous" => (link("&laquo; Previous", current_page - 1) if current_page > 1),
      "next" => (link("Next &raquo;", current_page + 1) if current_page < pages)
    }
  end

  private
    # The first and last page, and those near the current one, with an ellipsis for the ones left out.
    def parts
      return [] if pages < 2

      near = [ current_page - @window_size + 1, 1 ].max..[ current_page + @window_size - 1, pages ].min
      [ 1, *near, pages ].uniq.each_cons(2).flat_map { |page, following|
        following - page > 1 ? [ part(page), text("&hellip;") ] : [ part(page) ]
      } << part(pages)
    end

    def part(page)
      page == current_page ? text(page.to_s) : link(page.to_s, page)
    end

    def text(title) = { "title" => title, "url" => nil, "is_link" => false }
    def link(title, page) = { "title" => title, "url" => url_of(page), "is_link" => true }

    def url_of(page)
      return @url if page == 1

      "#{@url}#{@url.include?("?") ? "&" : "?"}#{PARAM}=#{page}"
    end

    # Of a number or text, as options are text. Nil for anything else.
    def positive_integer(value)
      number = value.to_s[/\A\s*0*([1-9]\d*)\s*\z/, 1] if value.is_a?(Integer) || value.is_a?(String)
      number&.to_i
    end
end
