require "test_helper"

class AdminCanonicalHostTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site(domain: "example.com")
    create_user(@site)
  end

  test "the admin works on both hosts whatever the setting, with CSRF protection on" do
    with_forgery_protection do
      [ true, false ].product(%w[ example.com www.example.com ]).each do |redirect, host|
        @site.update!(redirect_to_www: redirect)
        reset!
        host! host

        get exposit_admin.nodes_path
        assert_redirected_to "http://#{host}#{exposit_admin.new_user_session_path}"
        follow_redirect!
        post exposit_admin.user_session_path, headers: { "Origin" => "http://#{host}" },
          params: { authenticity_token: token(exposit_admin.user_session_path), user: { email: "admin@example.com", password: "password123" } }
        assert_redirected_to "http://#{host}#{exposit_admin.nodes_path}"

        get exposit_admin.settings_general_path
        assert_response :success
        patch exposit_admin.settings_general_path, headers: { "Origin" => "http://#{host}" },
          params: { authenticity_token: token(exposit_admin.settings_general_path), site: { redirect_to_www: redirect ? "0" : "1" } }
        assert_redirected_to "http://#{host}#{exposit_admin.settings_general_path}"
        assert_equal !redirect, @site.reload.redirect_to_www
      end
    end
  end

  test "the setting is a checkbox beside the domain, off by default" do
    sign_in @site.users.first
    get exposit_admin.settings_general_path

    assert_select "div:has(> input[name='site[domain]'][value='example.com'])" do
      assert_select "input[type=checkbox][name='site[redirect_to_www]']:not([checked])"
      assert_select "label[for=site_redirect_to_www]", "Redirect to www"
    end
    assert_select "small", /www address must also point to the server/
  end

  test "typing www checks the box" do
    sign_in @site.users.first
    patch exposit_admin.settings_general_path, params: { site: { domain: "www.example.com", redirect_to_www: "0" } }
    follow_redirect!

    assert_select "input[name='site[domain]'][value='example.com']"
    assert_select "input[type=checkbox][name='site[redirect_to_www]'][checked]"
  end

  test "links to the website go straight to its canonical host" do
    page = create_exhibit(@site, title: "Projects")
    sign_in @site.users.first
    host! "www.example.com:3183"

    assert_website_links page, "http://example.com:3183"
    @site.update!(redirect_to_www: true)
    assert_website_links page, "http://www.example.com:3183"

    # Only this host is signed in, and a private website needs that.
    @site.update!(redirect_to_www: false, private_site: true)
    assert_website_links page, "http://www.example.com:3183"
  end

  test "rejected settings don't change the link to the website" do
    sign_in @site.users.first
    patch exposit_admin.settings_general_path, params: { site: { domain: "not a domain", redirect_to_www: "1" } }

    assert_response :unprocessable_content
    assert_select "#admin-menu a[href='http://example.com/']", "Website ↗"
  end

  test "the template preview stays on the admin's host and knows the website's" do
    template = @site.templates.create!(name: "Draft", layout: "")
    sign_in @site.users.first
    get exposit_admin.edit_template_path(template)

    assert_select "iframe[src='/?preview_template=#{template.id}']"
    assert_select "[data-template-editor-website-host-value='example.com']"
  end

  private
    def assert_website_links(page, base)
      get exposit_admin.nodes_path
      assert_select "#admin-menu a[href='#{base}/']", "Website ↗"
      get exposit_admin.node_context_menu_path(page)
      assert_select "a[href='#{base}/projects']", "Preview ↗"
    end

    def token(action)
      css_select("form[action='#{action}'] input[name=authenticity_token]").first["value"]
    end

    def with_forgery_protection
      ActionController::Base.allow_forgery_protection = true
      yield
    ensure
      ActionController::Base.allow_forgery_protection = false
    end
end
