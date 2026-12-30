require "test_helper"

class FrontCanonicalHostTest < ActionDispatch::IntegrationTest
  LAYOUT = %(<link rel="canonical" href="https://{{ site.domain }}{{ page.path }}"><h1>{{ page.title }}</h1>).freeze

  setup do
    @site = create_site(domain: "example.com")
    @site.templates.create!(name: "Active", layout: LAYOUT, active: true)
    @page = create_exhibit(@site, title: "Projects", published: true)
  end

  test "with the box unchecked, www redirects to the bare domain" do
    assert_shown "http://example.com/projects", canonical: "https://example.com/projects"
    assert_moved "http://www.example.com/projects", "http://example.com/projects"
  end

  test "with the box checked, the bare domain redirects to www" do
    @site.update!(redirect_to_www: true)

    assert_shown "http://www.example.com/projects", canonical: "https://www.example.com/projects"
    assert_moved "http://example.com/projects", "http://www.example.com/projects"
  end

  test "scheme, port, path and query are kept" do
    { "https://www.example.com/" => "https://example.com/",
      "http://www.example.com:3183/projects?a=1&b=x%20y&c[]=%2F" => "http://example.com:3183/projects?a=1&b=x%20y&c[]=%2F",
      "https://www.example.com/za%C5%BC%C3%B3%C5%82%C4%87/b" => "https://example.com/za%C5%BC%C3%B3%C5%82%C4%87/b",
      "http://www.example.com//evil.example/x" => "http://example.com/evil.example/x" }.each { |from, to| assert_moved from, to }
  end

  test "HEAD redirects too" do
    head "http://www.example.com/projects"

    assert_response :moved_permanently
    assert_equal "http://example.com/projects", response.location
  end

  test "unknown hosts are a 404, never a redirect" do
    [ "www.other.com", "other.com", "www.www.example.com", "www.example.com.evil.com" ].each do |host|
      get "http://#{host}/projects"

      assert_response :not_found, host
      assert_nil response.location
    end
  end

  test "a forwarded host has to be a site's as well" do
    get "http://www.example.com/projects", headers: { "X-Forwarded-Host" => "www.evil.com" }

    assert_response :not_found
  end

  test "a host with a trailing dot or capitals doesn't loop" do
    assert_shown "http://EXAMPLE.com./projects", canonical: "https://example.com/projects"
  end

  test "x and www.x that are separate sites don't redirect to each other" do
    separate_www_sites.each do |site|
      site.templates.create!(name: "Active", layout: "{{ site.domain }}", active: true)
      create_exhibit(site, title: "Projects", published: true)

      get "http://#{site.domain}/projects"
      assert_response :success
      assert_equal site.domain, response.body
    end
  end

  test "uploads, favicons, assets and /up are served on both hosts" do
    @site.update!(favicon: uploaded("pixel.png", "image/png"))
    media = create_media_block(@page).blockable

    %w[ example.com www.example.com ].each do |host|
      [ @site.favicon_url, media.path, "/robots.txt", "/up" ].each do |path|
        get "http://#{host}#{path}"
        assert_response :success, "#{host}#{path}"
      end
    end
  end

  test "a signed-in user is redirected like everyone else" do
    sign_in_on "www.example.com"

    assert_moved "http://www.example.com/projects", "http://example.com/projects"
  end

  test "a private website is shown on the host the user signed in on, and redirects everyone else" do
    @site.update!(private_site: true)
    assert_moved "http://www.example.com/projects", "http://example.com/projects"
    get "http://example.com/projects"
    assert_response :service_unavailable

    sign_in_on "www.example.com"
    assert_shown "http://www.example.com/projects", canonical: "https://example.com/projects"
  end

  test "the template preview works on the host the user signed in on" do
    draft = @site.templates.create!(name: "Draft", layout: "Draft {{ site.domain }}")
    url = "http://www.example.com/projects?preview_template=#{draft.id}"
    assert_moved url, "http://example.com/projects?preview_template=#{draft.id}"

    sign_in_on "www.example.com"
    get url
    assert_response :success
    assert_equal "Draft example.com", response.body
    assert_moved "http://www.example.com/projects?preview_template=0", "http://example.com/projects?preview_template=0"
  end

  private
    def sign_in_on(host)
      create_user(@site)
      host! host
      post exposit_admin.user_session_path, params: { user: { email: "admin@example.com", password: "password123" } }
      assert_response :see_other
    end

    def assert_shown(url, canonical:)
      get url
      assert_response :success
      assert_select "link[rel=canonical][href=?]", canonical
    end

    def assert_moved(from, to)
      get from
      assert_response :moved_permanently
      assert_equal to, response.location
      assert_equal "no-store", response.headers["Cache-Control"], "browsers would remember the redirect"
    end
end
