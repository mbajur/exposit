require "test_helper"

class SiteTest < ActiveSupport::TestCase
  setup { @site = create_site }

  test "accepts each favicon type" do
    { "pixel.png" => "image/png", "icon.jpg" => "image/jpeg", "icon.ico" => "image/vnd.microsoft.icon", "icon.svg" => "image/svg+xml",
      "icon.gif" => "image/gif", "icon.webp" => "image/webp" }.each do |name, type|
      assert @site.update(favicon: uploaded(name, "application/octet-stream")), name
      assert_equal type, @site.reload.favicon.content_type
    end
  end

  test "rejects a favicon that isn't an image, whatever it is called" do
    html = { io: StringIO.new("<html><script>alert(1)</script></html>"), filename: "icon.png", content_type: "image/png" }

    [ uploaded("notes.txt", "text/plain"), html ].each do |file|
      assert_not @site.update(favicon: file)
      assert_equal [ "Favicon must be a PNG, JPG, ICO, SVG, GIF or WebP image" ], @site.errors.full_messages
    end
  end

  test "rejects a favicon that is too large" do
    png = file_fixture("pixel.png").binread

    assert @site.update(favicon: { io: StringIO.new(png.ljust(1.megabyte, "\0")), filename: "icon.png" })
    assert_not @site.update(favicon: { io: StringIO.new(png.ljust(1.megabyte + 1, "\0")), filename: "icon.png" })
    assert_equal [ "Favicon is too large (max 1 MB)" ], @site.errors.full_messages
  end

  test "a rejected favicon leaves the saved one's URL" do
    @site.update!(favicon: uploaded("pixel.png", "image/png"))
    url = @site.reload.favicon_url

    assert_not @site.update(favicon: uploaded("notes.txt", "text/plain"))
    assert_equal url, @site.favicon_url
    assert_equal url, Site.find(@site.id).favicon_url
  end

  test "Liquid gets the site's fields and its custom data" do
    @site.update!(custom: { "tagline" => "Hi", "title" => "Not this" })
    template = Liquid::Template.parse("{{ site.title }}|{{ site.domain }}|{{ site.tagline }}|{{ site.nope }}|{{ site.favicon_url }}")

    assert_equal "Test site|www.example.com|Hi||", template.render("site" => @site.to_liquid)
    assert_equal({ "tagline" => "Hi", "title" => "Test site", "domain" => "www.example.com", "favicon_url" => nil }, @site.to_liquid.as_json)
  end
end
