require "test_helper"

class FrontFaviconTest < ActionDispatch::IntegrationTest
  LAYOUT = '<head>{% if site.favicon_url %}<link rel="icon" href="{{ site.favicon_url }}">{% endif %}</head>'.freeze

  setup do
    @site = create_site
    @template = @site.templates.create!(name: "Icon", layout: LAYOUT, active: true)
    @exhibit = create_exhibit(@site, published: true)
  end

  test "a template links the favicon only when there is one" do
    get @exhibit.path
    assert_response :success
    assert_select "link", count: 0

    @site.update!(favicon: uploaded("pixel.png", "image/png"))
    get @exhibit.path
    assert_select "link[rel=icon][href=?]", @site.favicon_url
  end

  test "a page whose template doesn't use the favicon doesn't look it up" do
    @site.update!(favicon: uploaded("pixel.png", "image/png"))
    @template.update!(layout: "{{ site.title }}")

    assert_no_queries_match(/active_storage/) { get @exhibit.path }
    assert_equal "Test site", response.body
  end

  test "each type is served inline as an image, with scripts blocked" do
    { "pixel.png" => "image/png", "icon.jpg" => "image/jpeg", "icon.ico" => "image/vnd.microsoft.icon", "icon.svg" => "image/svg+xml",
      "icon.gif" => "image/gif", "icon.webp" => "image/webp" }.each do |name, type|
      @site.update!(favicon: uploaded(name, type))
      get @site.favicon_url

      assert_response :success
      assert_equal type, response.media_type
      assert_match(/\Ainline;/, response.headers["Content-Disposition"])
      assert_equal "nosniff", response.headers["X-Content-Type-Options"]
      assert_match(/default-src 'none';.*sandbox/, response.headers["Content-Security-Policy"])
      assert_equal file_fixture(name).binread, response.body
    end
  end

  test "other uploads aren't served as favicons" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("icon.svg").open, filename: "icon.svg")

    assert_raises(ActiveRecord::RecordNotFound) { Exposit::FaviconsController.new.send(:blob_scope).find_signed!(blob.signed_id) }
    get "/rails/favicons/#{blob.signed_id}/icon.svg"
    assert_response :not_found
    get "/rails/favicons/nonsense/icon.svg"
    assert_response :not_found
  end
end
