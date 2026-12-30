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

  test "a domain typed with www is stored without it, with the redirect on" do
    assert_equal [ "example.com", true, "www.example.com" ], hosts_of(@site)

    @site.update!(redirect_to_www: false)
    assert_equal [ "example.com", false, "example.com" ], hosts_of(@site)

    @site.update!(domain: " WWW.Example.org. ", redirect_to_www: false)
    assert_equal [ "example.org", true, "www.example.org" ], hosts_of(@site)

    @site.update!(domain: "shop.example.org")
    assert_equal [ "shop.example.org", true, "www.shop.example.org" ], hosts_of(@site)

    @site.update!(domain: "www.com", redirect_to_www: false)
    assert_equal [ "www.com", false, "www.com" ], hosts_of(@site)
  end

  test "the canonical host is the saved one" do
    assert_not @site.update(domain: "not a domain", redirect_to_www: false)
    assert_equal "www.example.com", @site.canonical_host
  end

  test "a site is found by its domain, with or without www, whatever the setting" do
    [ true, false ].each do |redirect|
      @site.update!(redirect_to_www: redirect)

      [ "example.com", "www.example.com", "WWW.EXAMPLE.COM." ].each { assert_equal @site, Site.for_host(it), it }
      [ "www.www.example.com", "shop.example.com", "wwwexample.com", "www.", "www", "", nil ].each { assert_nil Site.for_host(it), it.inspect }
    end

    local = create_site(domain: "localhost")
    assert_equal [ local, local ], [ Site.for_host("localhost"), Site.for_host("www.localhost") ]
  end

  test "two sites can't have the same host" do
    [ "example.com", "www.example.com", "www.www.example.com" ].each do |domain|
      other = Site.new(domain: domain)
      assert_not other.valid?, domain
      assert_equal [ "Domain has already been taken" ], other.errors.full_messages
    end

    assert Site.new(domain: "shop.example.com").valid?
  end

  test "x and www.x that were separate sites already stay so" do
    bare, www = separate_www_sites
    assert_equal [ bare, www ], [ Site.for_host("example.org"), Site.for_host("www.example.org") ]
    assert_equal [ "example.org", "www.example.org" ], [ bare, www ].map(&:canonical_host)

    [ bare, www ].each do |site|
      assert site.update(title: "Renamed", domain: site.domain, redirect_to_www: "0")
      assert_not site.update(redirect_to_www: true)
    end
  end

  test "Liquid gets the site's fields and its custom data" do
    @site.update!(custom: { "tagline" => "Hi", "title" => "Not this" })
    template = Liquid::Template.parse("{{ site.title }}|{{ site.domain }}|{{ site.tagline }}|{{ site.nope }}|{{ site.favicon_url }}")

    assert_equal "Test site|www.example.com|Hi||", template.render("site" => @site.to_liquid)
    assert_equal({ "tagline" => "Hi", "title" => "Test site", "domain" => "www.example.com", "favicon_url" => nil }, @site.to_liquid.as_json)

    @site.update!(redirect_to_www: false)
    assert_equal "example.com", @site.to_liquid.domain
  end

  private
    def hosts_of(site)
      [ site.domain, site.redirect_to_www, site.canonical_host ]
    end
end
