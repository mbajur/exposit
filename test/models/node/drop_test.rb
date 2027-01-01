require "test_helper"

class NodeDropTest < ActiveSupport::TestCase
  COMMON_KEYS = %w[
    id type title slug path parent_id position published hide_from_index description description_text
    custom_data created_at updated_at blocks blocks_count cover
  ].freeze
  TREE_KEYS = %w[ children children_count ].freeze

  setup do
    @site = create_site
    Current.site = @site
  end

  test "an exhibit has a format and can be password protected" do
    drop = create_exhibit(@site, password: "secret", format_key: "gallery").to_liquid

    assert_equal COMMON_KEYS + %w[ format password_protected ] + TREE_KEYS, drop.to_h.keys
    assert_equal "exhibit", drop["type"]
    assert_equal "gallery", drop["format"]
    assert_equal true, drop["password_protected"]
    assert_not_includes drop.to_h.to_s, "secret"
  end

  test "a link adds its url" do
    drop = create_link(@site, url: "https://example.com/a").to_liquid

    assert_equal COMMON_KEYS + %w[ format url password_protected ] + TREE_KEYS, drop.to_h.keys
    assert_equal "https://example.com/a", drop["url"]
    assert_equal false, drop["password_protected"]
    assert_equal({ "url" => "https://example.com/a" }, drop["custom_data"])
  end

  test "a file node adds its file, and is a file to templates" do
    node = FileNode.create!(site: @site, title: "CV", file: uploaded("notes.txt", "text/plain"))
    drop = node.to_liquid

    assert_equal COMMON_KEYS + %w[ file ] + TREE_KEYS, drop.to_h.keys
    assert_equal "file", drop["type"]
    assert_equal %w[ url filename mime_type size ], drop["file"].keys
    assert_nil FileNode.create!(site: @site, title: "Empty").to_liquid["file"]
  end

  test "the common fields" do
    parent = create_exhibit(@site, title: "Work")
    node = create_exhibit(@site, title: "Surf", parent: parent, published: true, description: "<p>Big <em>waves</em></p>").reload
    drop = node.to_liquid

    assert_equal [ node.id, "Surf", "surf", "/work/surf", parent.id, node.position, true, false ],
      %w[ id title slug path parent_id position published hide_from_index ].map { drop[it] }
    assert_includes drop["description"], "<p>Big <em>waves</em></p>"
    assert_equal "Big waves", drop["description_text"]
    assert_equal [ node.created_at.iso8601, node.updated_at.iso8601 ], [ drop["created_at"], drop["updated_at"] ]
  end

  test "templates can use the fields and no other method" do
    drops = [ create_exhibit(@site), create_link(@site), FileNode.create!(site: @site, title: "CV") ].map(&:to_liquid)

    drops.each do |drop|
      assert_equal drop.to_h.keys.to_set, drop.class.invokable_methods
      %w[ to_h as_json to_liquid invoke_drop node tree class send password nope ].each { assert_nil drop[it], it }
    end
    # Fields of other types.
    assert_equal [ nil, nil, nil ], [ drops[0]["url"], drops[1]["file"], drops[2]["format"] ]
  end

  test "children are the published ones, in order" do
    work = create_exhibit(@site, title: "Work")
    %w[ One Two ].each { |title| create_exhibit(@site, title: title, parent: work, published: true) }
    create_exhibit(@site, title: "Draft", parent: work)
    drop = work.reload.to_liquid

    assert_equal %w[ One Two ], drop["children"].map { it["title"] }
    assert_equal 2, drop["children_count"]
  end

  test "values are worked out once" do
    node = FileNode.create!(site: @site, title: "CV", description: "<p>Hi</p>", file: uploaded("notes.txt", "text/plain"))
    create_media_block(node)
    drop = FileNode.find(node.id).to_liquid

    %w[ description description_text custom_data children blocks cover file ].each do |field|
      first = drop[field]
      assert_no_queries { assert_same first, drop[field] }
    end
  end

  test "as_json and debug output have every field, down to the children's blocks" do
    work = create_exhibit(@site, title: "Work", published: true)
    create_media_block(create_exhibit(@site, title: "Surf", parent: work, published: true), title: "Dust")
    drop = work.reload.to_liquid

    [ drop.as_json, Template::DebugFilters.plain(drop) ].each do |data|
      assert_equal drop.to_h.keys, data.keys
      assert_equal drop["children"].first.to_h.keys, data["children"].first.keys
      assert_equal "Dust", data["children"].first["blocks"].first["media"]["title"]
      assert_equal data, JSON.parse(data.to_json)
    end
  end
end
