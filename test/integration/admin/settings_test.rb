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
end
