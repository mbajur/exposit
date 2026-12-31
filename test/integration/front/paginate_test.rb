require "test_helper"

class FrontPaginateTest < ActionDispatch::IntegrationTest
  LIST = "{% for block in page.blocks %}{{ block.media.title }}{{ block.text.body_text }} {% endfor %}".freeze
  CONTENT_TABLES = %w[ blocks media texts action_text_rich_texts active_storage_attachments active_storage_blobs ].freeze

  setup do
    @site = create_site
    @template = @site.templates.create!(name: "Test", layout: "", active: true)
    @work = create_exhibit(@site, title: "Work", published: true)
    fill @work, 1..7
  end

  test "inside the tag page.blocks holds the page's blocks, and outside all of them" do
    layout = "#{LIST}|{% paginate page.blocks by 3 %}#{LIST}{{ page.blocks.size }} {{ page.blocks.first.id }} {{ current.blocks | map: 'position' | join: ',' }} {{ page.blocks_count }}{% endpaginate %}|#{LIST}"
    all = "b1 b2 b3 b4 b5 b6 b7 "
    ids = @work.blocks.ids

    { 1 => "b1 b2 b3 3 #{ids[0]} 1,2,3 7", 2 => "b4 b5 b6 3 #{ids[3]} 4,5,6 7", 3 => "b7 1 #{ids[6]} 7 7" }.each do |page, shown|
      assert_equal "#{all}|#{shown}|#{all}", render_with(layout, page: page)
    end
  end

  test "current.blocks, and the page among nodes, are the same blocks" do
    layout = "{% paginate current.blocks by 2 %}#{LIST}{{ nodes.first.blocks.size }}{% endpaginate %}"

    assert_equal "b3 b4 2", render_with(layout, page: 2)
    assert_equal "b3 b4 ", render_with("{% paginate nodes.first.blocks by 2 %}#{LIST}{% endpaginate %}", page: 2)
  end

  test "blocks come in their order" do
    @work.blocks.last.update!(position: 1)

    assert_equal "b7 b1 b2 |b3 b4 b5 |b6 ", (1..3).map { render_with(tag(3), page: it) }.join("|")
  end

  test "only the page's blocks are read, with one query and one for their number" do
    render_with tag(3), page: 2

    assert_equal 3, @instantiated["Block"]
    assert_equal 3, @instantiated["Text"] + @instantiated["Media"]
    count, blocks = @queries.grep(/FROM "blocks"/)
    assert_match(/\ASELECT COUNT\(\*\)/, count)
    assert_match(/ORDER BY "blocks"."position" ASC, "blocks"."id" ASC LIMIT \? OFFSET \?/, blocks)
    assert_equal 2, queries_on("blocks")
  end

  test "the number of queries doesn't depend on the page, its size or the number of blocks" do
    render_with tag(4)
    few = @queries.size
    fill @work, 8..40

    [ [ 4, 1 ], [ 4, 5 ], [ 30, 1 ] ].each do |size, page|
      render_with tag(size), page: page
      assert_equal few, @queries.size
    end
  end

  test "blocks the template has already loaded are used" do
    render_with LIST
    all = @queries.size
    render_with "#{LIST}#{tag(3)}"

    assert_equal all, @queries.size
    assert_equal 1, queries_on("blocks")
  end

  test "?page= on a page without the tag changes nothing" do
    render_with "{{ page.title }} {{ page.blocks_count }}", page: 2

    assert_empty @queries.filter_map { it[/FROM "(\w+)"/, 1] } & CONTENT_TABLES
  end

  test "odd page numbers show the first page, or the last if past the end" do
    layout = "{% paginate page.blocks by 3 %}#{LIST}{{ paginate.current_page }}{% endpaginate %}"

    [ "page=", "page=0", "page=-1", "page=abc", "page=1.5", "page=2%27--", "page[]=2", "page[a]=2", "page[a][]=2", "page" ].each do |query|
      assert_equal "b1 b2 b3 1", render_with(layout, query: query), query
    end
    [ "page=4", "page=#{"9" * 100}" ].each do |query|
      assert_equal "b7 3", render_with(layout, query: query), query
    end
  end

  test "a node without blocks" do
    @work.blocks.each(&:destroy!)

    assert_equal "0 0", render_with("{% paginate page.blocks by 3 %}#{LIST}{{ paginate.items }} {{ paginate.pages }}{{ paginate | default_pagination }}{% endpaginate %}", page: 2)
  end

  test "links are for the current path and keep the other parameters, escaped" do
    links = "{% paginate page.blocks by 3 %}{{ paginate.previous.url }} {{ paginate.next.url }}{% endpaginate %}"

    assert_equal "/work /work?page=3", render_with(links, page: 2)
    assert_equal "/work?a%5B%5D=1&b=x+y /work?a%5B%5D=1&b=x+y&page=3", render_with(links, query: "b=x+y&page=2&a[]=1")

    render_with links, query: "page=2&q=%22%27%3E%3Cscript%3Ealert(1)%3C/script%3E&%3Cb%3E=1"
    assert_no_match(/["'<>]/, response.body)
    render_with "{% paginate page.blocks by 3 %}{{ paginate | default_pagination }}{% endpaginate %}", query: "page=2&copy=1&q=%22%3E%3Cscript%3E"
    assert_select "script", count: 0
    assert_select ".next a[href=?]", "/work?copy=1&q=%22%3E%3Cscript%3E&page=3"
  end

  test "links on the home page" do
    @work.update!(mount: "root")

    assert_equal " /?page=2", render_with("{% paginate page.blocks by 3 %}{{ paginate.previous.url }} {{ paginate.next.url }}{% endpaginate %}", path: "/")
  end

  test "links stay in the admin's template preview" do
    preview = @site.templates.create!(name: "Preview", layout: "preview {% paginate page.blocks by 3 %}#{LIST}{{ paginate | default_pagination }}{% endpaginate %}")
    sign_in create_user(@site)
    get "/work?preview_template=#{preview.id}"
    get css_select(".next a").first["href"]

    assert_match(/\Apreview b4 b5 b6 /, response.body)
    assert_select ".prev a[href=?]", "/work?preview_template=#{preview.id}"
  end

  test "default_pagination has Shopify's classes, in a nav" do
    render_with "{% paginate page.blocks by 1 %}{{ paginate | default_pagination }}{% endpaginate %}", page: 4

    assert_select "nav[aria-label=Pagination]" do
      assert_equal [ "prev", "page", "page", "page", "page current", "page", "page", "page", "next" ], css_select("nav > span").map { it["class"] }
      assert_select ".prev a[rel=prev][href=?]", "/work?page=3", text: "« Previous"
      assert_select ".page a[href='/work']", "1"
      assert_select ".page.current[aria-current=page]", "4"
      assert_select ".page.current a", count: 0
      assert_select ".next a[rel=next][href=?]", "/work?page=5", text: "Next »"
    end

    render_with "{% paginate page.blocks by 1 %}{{ paginate | default_pagination }}{% endpaginate %}"
    assert_select ".deco", "…"
    assert_select ".prev", count: 0
  end

  test "default_pagination takes texts and an anchor, and is empty for a single page or anything else" do
    render_with %({% paginate page.blocks by 3 %}{{ paginate | default_pagination: previous: "Newer", next: "Older &rarr;", anchor: 'a"b' }}{% endpaginate %}), page: 2
    assert_select ".prev a[href=?]", "/work#a%22b", text: "Newer"
    assert_select ".next a[href=?]", "/work?page=3#a%22b", text: "Older →"

    assert_equal "", render_with("{% paginate page.blocks by 7 %}{{ paginate | default_pagination }}{% endpaginate %}{{ page | default_pagination }}{{ nope | default_pagination }}")
  end

  test "in a format, with the size from an option" do
    layout = <<~LIQUID.delete("\n")
      {% format "default" %}{% option_text "per_page", default: "2" %}{% option_enum "rows", "3", "5" %}
      {% paginate page.blocks by options.per_page %}#{LIST}{% endpaginate %}/{% paginate page.blocks by options.rows %}#{LIST}{% endpaginate %}{% endformat %}
      {{ content }}|{% paginate page.blocks by 4 %}#{LIST}{% endpaginate %}
    LIQUID

    assert_equal "b3 b4 /b4 b5 b6 |b5 b6 b7 ", render_with(layout, page: 2)
    @work.update!(format_options: { per_page: "3", rows: "5" })
    assert_equal "b4 b5 b6 /b6 b7 |b5 b6 b7 ", render_with(layout, page: 2)
    @work.update!(format_options: { per_page: "lots" })
    assert_equal "b1 b2 b3 b4 b5 b6 b7 /b4 b5 b6 |b5 b6 b7 ", render_with(layout, page: 2)
  end

  test "in the layout of a type without formats" do
    file = FileNode.create!(site: @site, title: "CV", published: true)
    fill file, 1..3

    assert_equal "b3 ", render_with(tag(2), path: "/cv", page: 2)
  end

  test "children, nodes and assigned arrays can be paged through too" do
    %w[ A B C ].each { create_exhibit(@site, title: it, parent: @work, published: true) }
    create_exhibit(@site, title: "Info", published: true)

    assert_equal "C 1 3|3", render_with("{% paginate page.children by 2 %}{% for child in page.children %}{{ child.title }}{% endfor %} {{ page.children.size }} {{ page.children_count }}{% endpaginate %}|{{ page.children.size }}", page: 2)
    assert_equal "Info 2|2", render_with("{% paginate nodes by 1 %}{{ nodes | map: 'title' }} {{ paginate.items }}{% endpaginate %}|{{ nodes.size }}", page: 2)
    assert_equal "b5 b7 ", render_with("{% assign odd = page.blocks | where: 'type', 'text' %}{% paginate odd by 2 %}{% for block in odd %}{{ block.text.body_text }} {% endfor %}{% endpaginate %}", page: 2)
  end

  test "anything else says that it can't be paged through" do
    [ "page.title", "page.nope", "nope", "nope.blocks", "site.title", "page" ].each do |array|
      assert_includes render_with("{% paginate #{array} by 2 %}x{% endpaginate %}", errors: true), "Liquid error: Array '#{array}' is not paginateable."
    end
  end

  test "nested tags each have their own blocks, and break leaves nothing behind" do
    nested = "{% paginate page.blocks by 4 %}{% paginate page.blocks by 2 %}#{LIST}{{ paginate.pages }}{% endpaginate %}|#{LIST}{{ paginate.pages }}{% endpaginate %}|{{ paginate }}{{ page.blocks.size }}"
    assert_equal "b3 b4 4|b5 b6 b7 2|7", render_with(nested, page: 2)

    broken = "{% for i in (1..3) %}{% paginate page.blocks by 2 %}{{ page.blocks.size }}{% break %}{% endpaginate %}{% endfor %}|{{ page.blocks.size }}"
    assert_equal "2|7", render_with(broken)
  end

  test "another page's view counts for the same path" do
    @template.update!(layout: tag(3))
    [ "/work", "/work?page=2" ].each { get it, headers: { "User-Agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36" } }

    assert_equal [ "/work", "/work" ], @site.visits.pluck(:path)
  end

  private
    def tag(size) = "{% paginate page.blocks by #{size} %}#{LIST}{% endpaginate %}"

    # Texts and images in turn.
    def fill(node, numbers)
      numbers.each do |number|
        number.odd? ? node.blocks.create!(blockable: Text.new(site: @site, body: "<p>b#{number}</p>")) : create_media_block(node, title: "b#{number}")
      end
    end

    def render_with(layout, path: "/work", page: nil, query: page && "page=#{page}", errors: false)
      @template.update!(layout: layout)
      @queries = []
      @instantiated = Hash.new(0)
      on_query = ->(*, payload) { @queries << payload[:sql] unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) }
      on_records = ->(*, payload) { @instantiated[payload[:class_name]] += payload[:record_count] }
      ActiveSupport::Notifications.subscribed(on_query, "sql.active_record") do
        ActiveSupport::Notifications.subscribed(on_records, "instantiation.active_record") { get [ path, query ].compact.join("?") }
      end
      assert_response :success
      assert_not_includes response.body, "Liquid error" unless errors
      response.body
    end

    def queries_on(table) = @queries.count { it.include?(%(FROM "#{table}")) }
end
