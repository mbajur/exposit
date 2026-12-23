require "test_helper"

class AdminSettingsTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    sign_in create_user(@site)
  end

  test "settings leads to the general section" do
    get exposit_admin.settings_path

    assert_redirected_to exposit_admin.settings_general_path
  end

  test "the sections are on the left, the current one on the right" do
    get exposit_admin.settings_general_path

    assert_response :success
    assert_select "#admin-menu a[aria-current=page]", "Settings"
    assert_select ".node-split" do
      assert_select ".node-split__tree nav[aria-label=Settings] a.black[aria-current=page][href=?]:not([data-turbo-frame])",
        exposit_admin.settings_general_path, text: "General"
      assert_select "turbo-frame#node_panel.node-split__panel[target=_top]" do
        assert_select ".measure-wide h1.clip", "General"
        assert_select ".measure-wide form[action=?]", exposit_admin.settings_general_path do
          assert_select "input[type=text][name='site[title]'][value='Test site']"
          assert_select "input[type=text][name='site[domain]'][value='www.example.com']"
          assert_select "input[type=checkbox][name='site[private_site]']:not([checked])"
        end
      end
    end
    assert_select "h1", count: 1
  end

  test "a request for the right column alone keeps the same width" do
    get exposit_admin.settings_general_path, headers: { "Turbo-Frame" => "node_panel" }

    assert_response :success
    assert_select "turbo-frame#node_panel .measure-wide form"
    assert_select ".node-split, #admin-menu, nav", count: 0
  end

  test "saving updates the site and says so" do
    patch exposit_admin.settings_general_path, params: { site: { title: "Renamed", domain: "www.example.com", private_site: "1" } }

    assert_redirected_to exposit_admin.settings_general_path
    assert_equal [ "Renamed", true ], @site.reload.values_at(:title, :private_site)

    follow_redirect!
    assert_select "#node_panel p.green[role=status]", "Settings were saved."
    assert_select "input[type=checkbox][name='site[private_site]'][checked]"
  end

  test "a failed save shows the errors and the input beside the sections" do
    # As a browser sends it: current_page? would see the POST.
    post exposit_admin.settings_general_path, params: { _method: "patch", site: { title: "Renamed", domain: "not a domain" } }

    assert_response :unprocessable_content
    assert_select ".node-split__tree a.black[aria-current=page]", "General"
    assert_select "#node_panel ul.dark-red[role=alert] li", "Domain is invalid"
    assert_select "#node_panel input[name='site[title]'][value=Renamed]"
    assert_equal "Test site", @site.reload.title
  end

  test "a favicon can be uploaded, replaced and removed" do
    get exposit_admin.settings_general_path
    assert_select "form[enctype='multipart/form-data'] input[type=file][name='site[favicon]']"
    assert_select "#node_panel img, #site_remove_favicon", count: 0
    empty_field_id = css_select("input[type=file]").first["id"]

    save_settings favicon: uploaded("pixel.png", "image/png")
    assert_equal "pixel.png", @site.reload.favicon.filename.to_s
    follow_redirect!
    assert_select "#node_panel img[src=?]", @site.favicon_url
    assert_select "input[type=checkbox][name='site[favicon]'][value='']:not([checked])"
    assert_select "input[type=hidden][name='site[favicon]']", count: 0
    # Or the morph would keep the uploaded file chosen.
    field_id = css_select("input[type=file]").first["id"]
    assert_not_equal empty_field_id, field_id
    assert_select "label[for=?]", field_id, text: "Favicon"

    save_settings favicon: uploaded("icon.svg", "image/svg+xml")
    assert_equal "icon.svg", @site.reload.favicon.filename.to_s

    save_settings favicon: ""
    assert_not @site.reload.favicon.attached?
    follow_redirect!
    assert_select "#node_panel img", count: 0
  end

  test "saving other settings keeps the favicon" do
    @site.update!(favicon: uploaded("pixel.png", "image/png"))

    assert_no_changes -> { @site.reload.favicon.blob.id } do
      save_settings title: "Renamed"
    end
    assert_equal "Renamed", @site.title
  end

  test "a failed save shows the error and keeps the current favicon" do
    save_settings favicon: uploaded("notes.txt", "text/plain")
    assert_response :unprocessable_content
    assert_select "#node_panel ul[role=alert] li", "Favicon must be a PNG, JPG, ICO, SVG, GIF or WebP image"
    assert_select "#node_panel img", count: 0

    @site.update!(favicon: uploaded("pixel.png", "image/png"))
    [ { favicon: uploaded("notes.txt", "text/plain") },
      { favicon: uploaded("icon.svg", "image/svg+xml"), domain: "not a domain" },
      { favicon: "", domain: "not a domain" } ].each do |params|
      save_settings(**params)

      assert_response :unprocessable_content
      assert_select "#node_panel img[src=?]", @site.favicon_url
      assert_equal "pixel.png", Site.find(@site.id).favicon.filename.to_s
    end
  end

  test "another site's favicon can't be changed" do
    other = create_site(domain: "other.example.com", favicon: uploaded("pixel.png", "image/png"))

    save_settings favicon: uploaded("icon.svg", "image/svg+xml"), id: other.id
    assert_equal "icon.svg", @site.reload.favicon.filename.to_s
    assert_equal "pixel.png", other.reload.favicon.filename.to_s

    host! other.domain
    save_settings favicon: ""
    assert other.reload.favicon.attached?
  end

  private
    def save_settings(**attributes)
      patch exposit_admin.settings_general_path, params: { site: attributes }
    end
end
