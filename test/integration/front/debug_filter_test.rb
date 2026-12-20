require "test_helper"

class FrontDebugFilterTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @site.templates.create!(name: "Debug", layout: "{{ page | debug }}|{{ page.blocks.first.media | debug }}|{{ 'a<b' | debug }}", active: true)
    @exhibit = create_exhibit(@site, title: "Work <3", published: true)
    create_media_block(@exhibit, title: "Dust")
  end

  test "dumps values as escaped YAML in a debug_dump pre, like Rails' debug helper" do
    get "/#{@exhibit.slug}"

    assert_response :success
    dumps = css_select("pre.debug_dump").map(&:text)
    assert_equal 3, dumps.size

    page = YAML.safe_load(dumps[0])
    assert_equal "Work <3", page["title"]
    assert_equal "Dust", page["blocks"].first["media"]["title"]
    assert_equal "Dust", YAML.safe_load(dumps[1])["title"]
    assert_equal "a<b", YAML.safe_load(dumps[2])
    assert_includes response.body, "Work &lt;3"
  end
end
