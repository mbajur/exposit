require "test_helper"

class FrontPageBlocksTest < ActionDispatch::IntegrationTest
  LAYOUT = <<~LIQUID.freeze
    <ol>{% for block in page.blocks %}<li data-type="{{ block.type }}" data-position="{{ block.position }}">{% case block.type %}{% when "media" %}{{ block.media.url }}|{{ block.media.title }}|{{ block.media | media_file_url: width: 10 }}{% when "text" %}{{ block.text.body }}{% endcase %}</li>{% endfor %}</ol>
    <p id="count">{{ page.blocks.size }}/{{ page.blocks_count }}</p>
  LIQUID

  setup do
    @site = create_site
    @site.templates.create!(name: "Blocks", layout: LAYOUT, active: true)
    @exhibit = create_exhibit(@site, title: "Work", published: true)
  end

  test "page.blocks holds every block, in order, with each kind of content" do
    create_media_block(@exhibit, title: "Dust")
    @exhibit.blocks.create!(blockable: Text.new(site: @site, body: "<p>Hello <strong>world</strong></p>"))

    get "/#{@exhibit.slug}"

    assert_response :success
    assert_select "#count", "2/2"
    assert_select "li", 2
    assert_select "li[data-type=media]", %r{\A/rails/active_storage/.+\|Dust\|/rails/active_storage/}
    assert_select "li[data-type=text] strong", "world"
    assert_equal [ Block::TYPES.map(&:underscore) ].flatten.sort, css_select("li").map { _1["data-type"] }.sort
  end

  test "an unpublished page shown to a signed-in user still gets its blocks" do
    @exhibit.update!(published: false)
    @exhibit.blocks.create!(blockable: Text.new(site: @site, body: "<p>Draft</p>"))
    sign_in create_user(@site)

    get "/#{@exhibit.slug}"

    assert_select "li[data-type=text]", "Draft"
  end
end
