require "test_helper"

class TextSerializerTest < ActiveSupport::TestCase
  test "the body comes as HTML and as plain text" do
    text = Text.create!(site: create_site, body: "<p>Hello <strong>world</strong></p>")
    liquid = text.to_liquid

    assert_equal %w[ id body body_text ], liquid.keys
    assert_includes liquid["body"], "<p>Hello <strong>world</strong></p>"
    assert_equal "Hello world", liquid["body_text"]
  end
end
