require "test_helper"

# Pages load what their template uses, together for all the nodes of a loop.
class FrontLazyLoadingTest < ActionDispatch::IntegrationTest
  CONTENT_TABLES = %w[ blocks media texts action_text_rich_texts active_storage_attachments active_storage_blobs ].freeze

  setup do
    @site = create_site
    @template = @site.templates.create!(name: "Test", layout: "", active: true)
    @work = create_exhibit(@site, title: "Work", published: true)
    @info = create_exhibit(@site, title: "Info", published: true)
    [ @work, @info ].each { |parent| 2.times { create_child(parent) } }
    [ @work, @info ].each { fill(it) }
  end

  test "a menu loads no content" do
    render_with <<~LIQUID
      {{ page.title }} {{ page.blocks_count }} {{ page.children_count }}
      {% for node in nodes %}{{ node.path }}{% for child in node.children %}{{ child.path }} {{ child.blocks_count }}{% endfor %}{% endfor %}
    LIQUID

    assert_empty loaded_tables & CONTENT_TABLES
  end

  test "the page's description doesn't load blocks" do
    render_with "{{ page.description }}{{ page.description_text }}"

    assert_equal %w[ action_text_rich_texts ], loaded_tables & CONTENT_TABLES
    assert_equal 1, @queries.count { it.include?(%("action_text_rich_texts")) }
  end

  test "the page's own blocks don't load those of other nodes" do
    render_with "{% for node in nodes %}{{ node.title }}{% endfor %}{% for block in page.blocks %}{{ block.id }} {% endfor %}"

    assert_equal @work.blocks.ids, response.body.scan(/\d+/).map(&:to_i)
    assert_equal @work.blocks.count, instantiated("Block")
  end

  test "the page's children load their blocks together, and no other node's" do
    render_with "{% for child in page.children %}{{ child.blocks.first.media.url }}{% endfor %}"

    assert_equal 1, queries_on("blocks")
    assert_equal Block.where(node: @work.children).count, instantiated("Block")
  end

  test "each kind of content used in a loop takes the same queries however many nodes and blocks there are" do
    loops = {
      "covers" => "{% for child in page.children %}{{ child.blocks.first.media | media_file_url: width: 10 }}{% endfor %}",
      "covers alone" => "{% for node in nodes %}{{ node.cover.url }}{{ node.cover.description }}{% for child in node.children %}{{ child.cover.url }}{% endfor %}{% endfor %}",
      "blocks" => "{% for node in nodes %}{% for block in node.blocks %}{{ block.media.description }}{{ block.text.body }}{% endfor %}{% endfor %}",
      "descriptions" => "{% for child in page.children %}{{ child.description }}{% endfor %}",
      "files" => "{% for child in page.children %}{{ child.file.url }}{% endfor %}",
      "nested" => "{% for node in nodes %}{{ node.description }}{% for child in node.children %}{{ child.description }}{{ child.file.url }}{{ child.blocks.first.media.url }}{% endfor %}{% endfor %}",
      "debug" => "{{ nodes | debug }}{{ page | debug }}"
    }
    few = loops.transform_values { render_with(it).size }

    3.times { create_child(@work) }
    3.times do |i|
      parent = create_exhibit(@site, title: "More #{i}", published: true)
      fill(parent)
      2.times { create_child(parent) }
    end
    fill(@work)

    assert_equal few, loops.transform_values { render_with(it).size }
  end

  test "page is the same node as in nodes and children" do
    surf = @work.children.first
    render_with "{% for node in nodes %}{% for child in node.children %}{% if child == page and child == current %}{{ child.id }}{% endif %}{% endfor %}{% endfor %}", path: surf.path

    assert_equal surf.id.to_s, response.body
  end

  test "an unpublished page has its content and published children, but isn't in nodes" do
    @work.update!(published: false)
    @work.children.where.not(id: @work.children.first.id).update_all(published: false)
    sign_in create_user(@site)
    render_with <<~LIQUID.delete("\n")
      {{ page.title }} {{ page.published }} {{ page.description_text }} {{ page.blocks.size }}|
      {% for child in page.children %}{{ child.title }} {{ child.blocks.size }}{% endfor %}|{{ nodes | map: "title" }}
    LIQUID

    assert_equal "Work false About Work 2|#{@work.children.first.title} 2|Info", response.body
  end

  test "filters work on nodes as on hashes" do
    @info.update!(hide_from_index: true)
    {
      '{{ nodes | where: "hide_from_index", false | map: "title" | join: "," }}' => "Work",
      '{{ nodes | sort: "title" | map: "slug" | join: "," }}' => "info,work",
      '{% assign node = nodes | where: "type", "exhibit" | last %}{{ node.title }}' => "Info",
      '{{ nodes | find: "slug", "info" | map: "title" }}' => "Info",
      '{{ nodes | sum: "children_count" }} {{ nodes.size }} {{ nodes | size }}' => "8 2 2",
      '{{ nodes.first["title"] }} {{ nodes.first.nope }}{{ nodes.first.to_h }}' => "Work ",
      "{% if current.id == nodes.first.id and current.type == page.type %}same{% endif %}" => "same"
    }.each do |layout, expected|
      render_with layout
      assert_equal expected, response.body, layout
    end
  end

  private
    def create_child(parent)
      number = Node.count
      fill create_exhibit(@site, title: "Child #{number}", parent: parent, published: true)
      file = FileNode.create!(site: @site, title: "File #{number}", parent: parent, published: true, file: uploaded("notes.txt", "text/plain"))
      fill file
    end

    def fill(node)
      node.update!(description: "<p>About #{node.title}</p>")
      create_media_block(node, title: "Photo", description: "<p>Photo</p>")
      node.blocks.create!(blockable: Text.new(site: @site, body: "<p>Text</p>"))
    end

    def render_with(layout, path: @work.path)
      @template.update!(layout: layout)
      @queries = []
      @instantiated = Hash.new(0)
      on_query = ->(*, payload) { @queries << payload[:sql] unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
      on_records = ->(*, payload) { @instantiated[payload[:class_name]] += payload[:record_count] }
      ActiveSupport::Notifications.subscribed(on_query, "sql.active_record") do
        ActiveSupport::Notifications.subscribed(on_records, "instantiation.active_record") { get path }
      end
      assert_response :success
      assert_not_includes response.body, "Liquid error"
      @queries
    end

    def loaded_tables = @queries.filter_map { it[/FROM "(\w+)"/, 1] }.uniq

    def queries_on(table) = @queries.count { it.include?(%(FROM "#{table}")) }

    def instantiated(class_name) = @instantiated[class_name]
end
