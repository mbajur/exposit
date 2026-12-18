require "test_helper"

class AdminTemplatesTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    Current.site = @site
    sign_in create_user(@site)
  end

  test "the Liquid editor can go full screen on its own" do
    template = @site.templates.create!(name: "Default", layout: "{{ content }}")

    get exposit_admin.edit_template_path(template)

    assert_response :success
    assert_select "[data-controller=fullscreen]" do
      assert_select "button[data-action='fullscreen#toggle']", "Full screen"
      assert_select "textarea[name='template[layout]'][data-controller=code-editor]"
    end
    assert_select "[data-action*=toggleExpanded]", count: 0
  end

  test "the new template form has it too" do
    get exposit_admin.new_template_path

    assert_select "[data-controller=fullscreen] textarea[name='template[layout]']"
  end
end
