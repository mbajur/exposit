require "test_helper"

class AdminTemplatesTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    Current.site = @site
    sign_in create_user(@site)
    @template = @site.templates.create!(name: "Default", layout: "{{ content }}")
  end

  test "edit fills the whole window: no admin menu or padding, Liquid editor, resize handle, preview" do
    get exposit_admin.edit_template_path(@template)

    assert_response :success
    assert_select "#admin-menu", count: 0
    assert_select "body > div.overflow-auto:not(.ph3) > .template-editor"
    assert_select ".template-editor[data-controller=template-editor]" do
      assert_select "form#template_form.template-editor__code" do
        assert_select "textarea[name='template[layout]'][data-controller=code-editor]"
        assert_select "input[type=submit][value='Save changes']"
        assert_select "a[href=?][aria-label='Back to templates']", exposit_admin.templates_path
        assert_select "button[aria-label='Template settings'][data-action='template-editor#openSettings']"
      end
      assert_select ".template-editor__divider[role=separator][data-action*='template-editor#resizeStart']"
      assert_select "iframe.template-editor__preview[src$=?]", "/?preview_template=#{@template.id}"
    end
  end

  test "name and active are in the settings dialog, inside the form" do
    get exposit_admin.edit_template_path(@template)

    assert_select "form#template_form dialog.template-editor__settings" do
      assert_select "input[name='template[name]'][value=Default]"
      assert_select "input[type=checkbox][name='template[active]']"
      assert_select "label.ttl[for=template_name]"
      assert_select ".template-help"
    end
    assert_select "dialog input[name='template[layout]'], dialog textarea[name='template[layout]']", count: 0
  end

  test "saving from the editor answers with the errors area as a turbo stream" do
    patch exposit_admin.template_path(@template), params: { template: { name: "Renamed", layout: "{{ page.title }}" } },
      headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }

    assert_response :success
    assert_select "turbo-stream[action=update][target=template_errors]"
    assert_equal [ "Renamed", "{{ page.title }}" ], @template.reload.values_at(:name, :layout)
  end

  test "an invalid template is shown in the editor again" do
    patch exposit_admin.template_path(@template), params: { template: { layout: "{% if %}" } }

    assert_response :unprocessable_content
    assert_select ".template-editor #template_errors li"
  end

  test "other screens keep the admin menu and padding" do
    get exposit_admin.templates_path

    assert_select "#admin-menu"
    assert_select "body > div.ph3.ph5-ns"
  end

  test "the new template form keeps the plain page with the full screen editor" do
    get exposit_admin.new_template_path

    assert_select "#admin-menu"
    assert_select "[data-controller=fullscreen] textarea[name='template[layout]']"
    assert_select ".template-help"
  end
end
