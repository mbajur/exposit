require "test_helper"

# Without the paginate tag templates get the first 50 blocks of a node.
class FrontBlocksLimitTest < ActionDispatch::IntegrationTest
  LIST = "{% for block in page.blocks %}{{ block.text.body_text }} {% endfor %}".freeze

  setup do
    @site = create_site
    @template = @site.templates.create!(name: "Test", layout: "", active: true)
    @work = create_exhibit(@site, title: "Work", published: true)
  end

  test "up to 50 blocks are all there, and of more the first 50, with the count of all" do
    layout = "#{LIST}|{{ page.blocks.size }} {{ current.blocks.size }} {{ page.blocks_count }}"

    fill @work, 50
    assert_equal "#{names(1..50)}|50 50 50", render_with(layout)
    fill @work, 1
    assert_equal "#{names(1..50)}|50 50 51", render_with(layout)
    fill @work, 9
    assert_equal "#{names(1..50)}|50 50 60", render_with(layout)
    assert_equal 50, @instantiated["Block"]
    assert_equal 50, @instantiated["Text"]
  end

  test "in the usual order" do
    fill @work, 51
    @work.blocks.last.update!(position: 1)

    assert_equal names([ 51, *1..49 ]), render_with(LIST)
  end

  test "in formats too" do
    fill @work, 52

    assert_equal names(1..50), render_with(%({% format "default" %}#{LIST}{% endformat %}{{ content }}))
  end

  test "each of several nodes has its first 50, loaded together with one query" do
    layout = "{% for child in page.children %}{{ child.title }}:{% for block in child.blocks %}{{ block.text.body_text }} {% endfor %}{{ child.blocks_count }};{% endfor %}"
    sizes = { "A" => 51, "B" => 2, "C" => 0, "D" => 55 }
    sizes.each { |title, size| fill create_exhibit(@site, title: title, parent: @work, published: true), size }

    assert_equal sizes.map { |title, size| "#{title}:#{names(1..[ size, 50 ].min)}#{size};" }.join, render_with(layout)
    assert_equal 102, @instantiated["Block"]
    assert_equal 1, queries_on("blocks")
    all = @queries.size

    fill create_exhibit(@site, title: "E", parent: @work, published: true), 60
    render_with layout
    assert_equal all, @queries.size
  end

  test "paginate shows more than 50 to a page" do
    fill @work, 120

    assert_equal names(1..100), render_with(tag(100))
    assert_equal names(101..120), render_with(tag(100), page: 2)
    assert_equal names(1..120), render_with(tag(250))
    assert_equal "120 3 120", render_with("{% paginate page.blocks by 50 %}{{ paginate.items }} {{ paginate.pages }} {{ page.blocks_count }}{% endpaginate %}")
  end

  test "blocks read before paginate aren't taken for all of them" do
    fill @work, 60

    assert_equal "#{names(1..50)}|#{names(1..60)}|#{names(1..50)}", render_with("#{LIST}|#{tag(100)}|#{LIST}")
    assert_equal "#{names(1..50)}|#{names(41..60)}|60", render_with("#{LIST}|#{tag(40)}|{% paginate page.blocks by 1 %}{{ paginate.items }}{% endpaginate %}", page: 2)
    assert_equal "#{names(41..60)}|#{names(1..50)}", render_with("#{tag(40)}|#{LIST}", page: 2)
  end

  test "pages within the first 50 use the blocks already read" do
    fill @work, 60
    render_with "#{LIST}#{tag(25)}", page: 2

    assert_equal 50, @instantiated["Block"]
    assert_equal 2, queries_on("blocks")
  end

  test "exactly 50 blocks read before paginate" do
    fill @work, 50

    assert_equal "#{names(1..50)}|#{names(31..50)}", render_with("#{LIST}|#{tag(30)}", page: 2)
  end

  test "children and nodes aren't limited" do
    51.times { create_exhibit(@site, title: "N#{it}", parent: @work, published: true) }
    @work.children.each { it.update!(parent: nil) }
    51.times { create_exhibit(@site, title: "C#{it}", parent: @work, published: true) }

    assert_equal "51 52", render_with("{{ page.children.size }} {{ nodes.size }}")
  end

  private
    def tag(size) = "{% paginate page.blocks by #{size} %}#{LIST}{% endpaginate %}"
    def names(numbers) = numbers.map { "b#{it} " }.join

    def fill(node, count)
      size = node.blocks.count
      count.times { node.blocks.create!(blockable: Text.new(site: @site, body: "<p>b#{size + it + 1}</p>")) }
    end

    def render_with(layout, page: nil)
      @template.update!(layout: layout)
      @queries = []
      @instantiated = Hash.new(0)
      on_query = ->(*, payload) { @queries << payload[:sql] unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) }
      on_records = ->(*, payload) { @instantiated[payload[:class_name]] += payload[:record_count] }
      ActiveSupport::Notifications.subscribed(on_query, "sql.active_record") do
        ActiveSupport::Notifications.subscribed(on_records, "instantiation.active_record") { get [ "/work", page && "page=#{page}" ].compact.join("?") }
      end
      assert_response :success
      assert_not_includes response.body, "Liquid error"
      response.body
    end

    def queries_on(table) = @queries.count { it.start_with?("SELECT") && it.include?(%(FROM "#{table}")) }
end
