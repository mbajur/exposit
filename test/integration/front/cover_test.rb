require "test_helper"

# A node's cover is its first photo, loaded without the rest of its blocks.
class FrontCoverTest < ActionDispatch::IntegrationTest
  CONTENT_TABLES = %w[ blocks media texts action_text_rich_texts active_storage_attachments active_storage_blobs ].freeze
  COVER_TABLES = %w[ blocks media active_storage_attachments active_storage_blobs ].freeze
  COVER = "{{ page.cover.title }}".freeze
  BLOCKS = "{% for block in page.blocks %}{{ block.media.title }}{{ block.text.body_text }} {% endfor %}".freeze
  THUMBNAILS = "{% for child in page.children %}{{ child.title }}:{{ child.cover.title }} {% endfor %}".freeze

  setup do
    @site = create_site
    @template = @site.templates.create!(name: "Test", layout: "", active: true)
    @work = create_exhibit(@site, title: "Work", published: true)
  end

  test "is the first photo in the usual order, skipping texts and videos" do
    add_text @work
    add_video @work, "clip"
    add_photos @work, "a", "b"
    assert_equal "a a a", render_with("{{ page.cover.title }} {{ current.cover.title }} {{ nodes.first.cover.title }}")

    @work.blocks.last.update!(position: 1)
    assert_equal "b", render_with(COVER)
    assert_equal "b", render_with("{% assign first = page.blocks.first %}#{COVER}")
  end

  test "is nil without a photo, whether the blocks are loaded or not" do
    layout = "{% if page.cover %}yes{% else %}no{% endif %}{{ page.cover.url }}{{ page.cover | media_file_url: width: 10 }}"
    [ -> { }, -> { add_text @work }, -> { add_video @work, "clip" } ].each do |add|
      add.call
      assert_equal "no", render_with(layout)
      assert_equal "no", render_with("{% assign blocks = page.blocks %}#{layout}")
    end

    add_photos @work, "a"
    assert_match(/\Ayes/, render_with(layout))
  end

  test "is the same media as in the block, in url and filters" do
    add_photos @work, "a"
    fields = %w[ id url type mime_type filename title description description_text size width height ].map { "{{ m.#{it} }}" }.join("|")
    show = ->(media) { "{% assign m = #{media} %}#{fields}|{{ m | media_file_url: width: 1600, format: 'webp' }}" }

    assert_equal render_with(show.("page.blocks.first.media")), render_with(show.("page.cover"))
    assert_match(/webp\z/, rendered_page)
  end

  test "every type of node has one, in formats and layouts" do
    link = create_link(@site, title: "Shop", published: true)
    file = FileNode.create!(site: @site, title: "CV", published: true)
    [ @work, link, file ].each { add_photos it, it.title }

    assert_equal "Work Shop CV ", render_with("{% for node in nodes %}{{ node.cover.title }} {% endfor %}")
    assert_equal "CV", render_with(COVER, path: "/cv")
    assert_equal "Work|Work", render_with(%({% format "default" %}#{COVER}{% endformat %}{{ content }}|#{COVER}))
  end

  test "loads one photo with its file, and nothing else" do
    add_text @work
    add_photos @work, "a", "b", "c"
    render_with "{{ page.cover.url }}{{ page.cover | media_file_url: width: 10 }}{% if page.cover %}{{ page.cover.width }}{% endif %}"

    assert_equal COVER_TABLES.sort, content_queries.sort
    assert_equal [ 1, 1, 1, 1, 0, 0 ], instantiated("Block", "Media", "ActiveStorage::Attachment", "ActiveStorage::Blob", "Text", "ActionText::RichText")
  end

  test "templates without it load nothing for it" do
    add_photos @work, "a"
    render_with "{{ page.title }}{{ page.blocks_count }}{% for node in nodes %}{{ node.title }}{% endfor %}"

    assert_empty content_queries
  end

  test "in paginate and on its other pages it's still the first photo of all" do
    add_text @work
    add_photos @work, "a", "b", "c", "d"
    layout = "#{COVER}|{% paginate page.blocks by 2 %}#{BLOCKS}#{COVER}{% endpaginate %}|#{COVER}"

    assert_equal "a|text a a|a", render_with(layout)
    assert_equal "a|b c a|a", render_with(layout, page: 2)
    assert_equal "a|d a|a", render_with(layout, page: 3)
  end

  test "next to paginate, only the page's blocks and the cover are loaded" do
    add_text @work
    add_photos @work, *"a".."h"
    layout = %({% format "default" %}{% paginate page.blocks by 3 %}#{BLOCKS}{% endpaginate %}{% endformat %}#{COVER}|{{ content }})

    # The first page has the cover already.
    assert_equal "a|text a b ", render_with(layout)
    assert_equal [ 3, 2, 1 ], instantiated("Block", "Media", "Text")
    assert_equal 2, content_queries.count("blocks")

    assert_equal "a|c d e ", render_with(layout, page: 2)
    assert_equal [ 4, 4, 0 ], instantiated("Block", "Media", "Text")
    assert_equal 3, content_queries.count("blocks")
  end

  test "a first page without a photo doesn't mean there is none" do
    3.times { add_text @work }
    add_photos @work, "a"

    assert_equal "text text |a", render_with("{% paginate page.blocks by 2 %}#{BLOCKS}{% endpaginate %}|#{COVER}")
  end

  test "blocks already loaded are used" do
    add_text @work
    add_photos @work, "a", "b"
    render_with BLOCKS
    without = @queries.size

    assert_equal "text a b a", render_with("#{BLOCKS}#{COVER}")
    assert_equal without, @queries.size
  end

  test "of more than 50 blocks, the loaded ones are used only if they have a photo" do
    50.times { add_text @work }
    add_photos @work, "late"
    assert_equal "50 late", render_with("{{ page.blocks.size }} #{COVER}")
    assert_equal 51, instantiated("Block").sole
    assert_equal 2, content_queries.count("blocks")

    @work.blocks.last.update!(position: 50)
    add_photos @work, "later"
    assert_equal "50 late", render_with("{{ page.blocks.size }} #{COVER}")
    assert_equal 1, content_queries.count("blocks")
  end

  test "children load theirs together, with the same queries however many there are" do
    add_photos @work, "own"
    { "A" => %w[ a1 a2 ], "B" => [], "C" => %w[ c1 ] }.each { |title, photos| create_child title, photos }
    assert_equal "A:a1 B: C:c1 ", render_with(THUMBNAILS)
    assert_equal COVER_TABLES.sort, content_queries.sort
    assert_equal [ 2, 2, 0 ], instantiated("Block", "Media", "Text")
    few = @queries.size

    5.times { create_child "N#{it}", %w[ n1 n2 n3 ] }
    render_with THUMBNAILS
    assert_equal few, @queries.size
    assert_equal [ 7, 7, 0 ], instantiated("Block", "Media", "Text")
  end

  test "the page's alone, then siblings together, then all the rest" do
    parents = %w[ P Q R ].map { create_exhibit(@site, title: it, published: true) }
    [ @work, *parents ].each do |parent|
      add_photos parent, parent.title
      2.times { create_child "#{parent.title}#{it}", [ "#{parent.title}#{it}" ], parent: parent }
    end

    render_with COVER
    assert_equal [ 1 ], instantiated("Block")
    render_with "#{COVER}#{THUMBNAILS}"
    assert_equal [ 3 ], instantiated("Block")

    assert_equal "Work Work0 Work1 P P0 P1 Q Q0 Q1 R R0 R1 ",
      render_with("{% for node in nodes %}{{ node.cover.title }} {% for child in node.children %}{{ child.cover.title }} {% endfor %}{% endfor %}")
    assert_equal [ 12 ], instantiated("Block")
    # The page, its children, and the rest.
    assert_equal 3, content_queries.count("blocks")
  end

  test "descriptions of covers are loaded together, and only when used" do
    render = -> { render_with("{% for child in page.children %}{{ child.cover.description_text }}{{ child.cover.description }}{% endfor %}") }
    2.times { create_child "A#{it}", %w[ a b ] }
    assert_includes render.call, "About a"
    assert_equal 1, content_queries.count("action_text_rich_texts")
    assert_equal [ 2 ], instantiated("ActionText::RichText")

    3.times { create_child "B#{it}", %w[ a b ] }
    render.call
    assert_equal 1, content_queries.count("action_text_rich_texts")
  end

  private
    def add_text(node) = node.blocks.create!(blockable: Text.new(site: @site, body: "<p>text</p>"))
    def add_photos(node, *titles) = titles.each { create_media_block(node, title: it, description: "<p>About #{it}</p>") }

    def add_video(node, title)
      create_media_block(node, title: title).media.file.blob.update_columns(content_type: "video/mp4")
    end

    # With a text first.
    def create_child(title, photos, parent: @work)
      child = create_exhibit(@site, title: title, parent: parent, published: true)
      add_text child
      add_photos child, *photos
    end

    def render_with(layout, path: "/work", page: nil)
      @template.update!(layout: layout)
      @queries = []
      @instantiated = Hash.new(0)
      on_query = ->(*, payload) { @queries << payload[:sql] unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) }
      on_records = ->(*, payload) { @instantiated[payload[:class_name]] += payload[:record_count] }
      ActiveSupport::Notifications.subscribed(on_query, "sql.active_record") do
        ActiveSupport::Notifications.subscribed(on_records, "instantiation.active_record") { get [ path, page && "page=#{page}" ].compact.join("?") }
      end
      assert_response :success
      assert_not_includes rendered_page, "Liquid error"
      rendered_page
    end

    # The content table each query reads.
    def content_queries = @queries.filter_map { it[/FROM "(\w+)"/, 1] }.select { it.in?(CONTENT_TABLES) }

    def instantiated(*class_names) = class_names.map { @instantiated[it] }
end
