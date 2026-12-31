require "test_helper"

class NodeSerializerTest < ActiveSupport::TestCase
  NODE_KEYS = %w[
    id type title slug path parent_id position published hide_from_index description description_text
    custom_data created_at updated_at blocks blocks_count
  ].freeze

  setup do
    @site = create_site
    Current.site = @site
  end

  test "an exhibit has a format and can be password protected" do
    liquid = create_exhibit(@site, password: "secret").to_liquid

    assert_equal NODE_KEYS + %w[ format password_protected ], liquid.keys
    assert_equal "exhibit", liquid["type"]
    assert_equal true, liquid["password_protected"]
    assert_not_includes liquid.to_s, "secret"
  end

  test "a link adds its url" do
    liquid = create_link(@site, url: "https://example.com/a").to_liquid

    assert_equal NODE_KEYS + %w[ format url password_protected ], liquid.keys
    assert_equal "https://example.com/a", liquid["url"]
    assert_equal({ "url" => "https://example.com/a" }, liquid["custom_data"])
  end

  test "a file node adds its file, and is a file to templates" do
    node = FileNode.create!(site: @site, title: "CV", file: uploaded("notes.txt", "text/plain"))
    liquid = node.to_liquid

    assert_equal NODE_KEYS + %w[ file ], liquid.keys
    assert_equal "file", liquid["type"]
    assert_equal %w[ url filename mime_type size ], liquid["file"].keys
  end
end
