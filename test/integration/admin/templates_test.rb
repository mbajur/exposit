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
    assert_select "body > div.overflow-auto:not(.px-4) > .template-editor"
    assert_select ".template-editor[data-controller=template-editor]" do
      assert_select "form#template_form.template-editor__code" do
        assert_select "textarea[name='template[layout]'][data-controller=code-editor]"
        assert_select "input[type=submit][value='Save changes']"
        assert_select "a[href=?][aria-label='Back to templates']", exposit_admin.template_path(@template)
        { "Settings" => "template_settings", "Help" => "template_help" }.each do |label, dialog|
          assert_select "button.lowercase[type=button][aria-haspopup=dialog][data-action='template-editor#openDialog'][data-template-editor-dialog-param=#{dialog}]", label
        end
      end
      assert_select ".template-editor__divider[role=separator][data-action*='template-editor#resizeStart']"
      assert_select "iframe.template-editor__preview[src$=?]", "/?preview_template=#{@template.id}"
    end
  end

  test "name and active are in the settings dialog, inside the form" do
    get exposit_admin.edit_template_path(@template)

    assert_select "form#template_form dialog#template_settings" do
      assert_select "input[name='template[name]'][value=Default]"
      assert_select "input[type=checkbox][name='template[active]']"
      assert_select "label.lowercase[for=template_name]"
      assert_select ".template-help", count: 0
    end
    assert_select "dialog input[name='template[layout]'], dialog textarea[name='template[layout]']", count: 0
  end

  test "the help is in its own dialog, outside the form" do
    get exposit_admin.edit_template_path(@template)

    assert_select ".template-editor > dialog#template_help[aria-labelledby=template_help_title]" do
      assert_select "h2#template_help_title", "Help"
      assert_select ".template-help dt code", "{{ content }}"
      assert_select ".template-help dt code", '{{ block.media | media_file_url: width: 800, format: "webp" }}'
      assert_select ".template-help dt code", "{{ page.cover | media_file_url: width: 1600 }}"
      assert_select ".template-help pre code", /{% paginate page\.blocks by 24 %}.+{% endpaginate %}/m
      assert_select "button[type=button]", "Done"
    end
    assert_select "form .template-help", count: 0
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
    assert_select "body > div.px-4.md\\:px-16"
  end

  test "the new template form keeps the plain page with the full screen editor" do
    get exposit_admin.new_template_path

    assert_select "#admin-menu"
    assert_select "[data-controller=fullscreen] textarea[name='template[layout]']"
    assert_select ".template-help"
  end

  test "creating leads to the editor, which says so" do
    post exposit_admin.templates_path, params: { template: { name: "Fresh", layout: "{{ content }}" } }

    assert_redirected_to exposit_admin.edit_template_path(@site.templates.find_by!(name: "Fresh"))
    follow_redirect!
    assert_select ".template-editor [role=status]", "Template was successfully created."
  end

  test "a failed create shows the form with its errors and input" do
    assert_no_difference -> { Template.count } do
      post exposit_admin.templates_path, params: { template: { name: "", layout: "{{ page.title }}" } }
    end

    assert_response :unprocessable_content
    assert_select "#template_errors li", /Name/
    assert_select "textarea[name='template[layout]']", /page\.title/
  end

  test "updating without Turbo stays on the editor" do
    patch exposit_admin.template_path(@template), params: { template: { name: "Renamed" } },
      headers: { "Referer" => exposit_admin.templates_url }

    assert_redirected_to exposit_admin.edit_template_path(@template)
    follow_redirect!
    assert_select ".template-editor h1", "Renamed"
    assert_select ".template-editor [role=status]", "Template was successfully updated."
  end

  test "a failed save from the editor answers with the errors, and the next one clears them" do
    patch exposit_admin.template_path(@template), params: { template: { layout: "{% if %}" } }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_select "turbo-stream[target=template_errors] li"

    patch exposit_admin.template_path(@template), params: { template: { layout: "{{ page.title }}" } }, as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream", count: 1
    assert_select "turbo-stream[action=update][target=template_errors] li", count: 0
  end

  test "a template is destroyed from the settings dialog and leads to the list" do
    get exposit_admin.edit_template_path(@template)

    assert_select "dialog button[type=submit][form=template_destroy]", "Destroy this template"
    assert_select "form#template_form form", count: 0
    assert_select "form#template_destroy[action=?][data-turbo-confirm]", exposit_admin.template_path(@template) do
      assert_select "input[name=_method][value=delete]"
    end

    delete exposit_admin.template_path(@template)

    assert_redirected_to exposit_admin.templates_path
    follow_redirect!
    assert_select "p", "Template was successfully destroyed."
    assert_not Template.exists?(@template.id)
  end

  test "the boxes hold the name, last update and active status, and select their template" do
    @template.update!(active: true, layout: %({% format "gallery" %}{% endformat %}))
    other = @site.templates.create!(name: "Other")
    get exposit_admin.templates_path

    assert_select ".node-split .node-split__tree .template-grid" do
      assert_select "li#template_#{@template.id}" do
        assert_select "a", 1
        assert_select "a[href=?][data-turbo-frame=node_panel]", exposit_admin.template_path(@template), "Default"
        assert_select "div", /Updated less than a minute ago/
        assert_select "span.rounded-full", "Active"
      end
      assert_select "li#template_#{other.id} span.rounded-full", count: 0
      assert_select "code, form, button", count: 0
      assert_select "> li:last-child a[href=?]", exposit_admin.new_template_path, /Add template/
    end
    assert_select "p.text-danger", count: 0
  end

  test "without a selection the panel explains the page, as the nodes index does" do
    get exposit_admin.templates_path

    assert_select "turbo-frame#node_panel[data-turbo-action=advance] h2", "Templates"
    assert_select "head meta[name=turbo-cache-control][content=no-cache]"
    assert_select "article, body style", count: 0
  end

  test "an unknown template is not found" do
    get exposit_admin.template_path(0)

    assert_response :not_found
  end

  test "another site's template is not found" do
    get exposit_admin.template_path(create_site(domain: "other.example.com").templates.create!(name: "Theirs"))

    assert_response :not_found
  end

  test "show has the list on the left, with its box marked, and the details in the panel" do
    @template.update!(layout: %({% format "gallery" %}{% option_enum "size", "sm", "lg" %}{% endformat %}{% format "poster" %}{% endformat %}))
    @template.update_columns(created_at: Time.utc(2026, 1, 5, 9, 30), updated_at: Time.utc(2026, 2, 6, 10, 45))
    @site.templates.create!(name: "Other")
    get exposit_admin.template_path(@template)

    assert_select ".node-split__tree .template-grid li[id^=template_]", 2
    assert_select "#node_panel style", /#template_#{@template.id} \{/
    assert_select "#node_panel article" do
      assert_select "h1", "Default"
      assert_select "span.rounded-full", count: 0
      assert_select "time", "January 5, 2026, 09:30 UTC"
      assert_select "time", "February 6, 2026, 10:45 UTC"
      assert_select "dd", /gallery\s+–\s+size \(sm \| lg, default sm\)/
      assert_select "dd", /poster/
      assert_select "form[method=get][action=?] button", exposit_admin.edit_template_path(@template), "Edit"
      assert_select "form[method=get][target=_blank]" do
        assert_select "input[name=preview_template][value=?]", @template.id.to_s
        assert_select "button", "Preview ↗"
      end
      assert_select "form[action=?][data-turbo-confirm] button", exposit_admin.activate_template_path(@template), "Activate"
    end
  end

  test "the active template's details have the pill and no activate button" do
    @template.update!(active: true)
    get exposit_admin.template_path(@template)

    assert_select "article span.rounded-full", "Active"
    assert_select "article button", text: "Activate", count: 0
  end

  test "choosing a box loads only the panel" do
    get exposit_admin.template_path(@template), headers: { "Turbo-Frame" => "node_panel" }

    assert_select "turbo-frame#node_panel article h1", "Default"
    assert_select "turbo-frame#node_panel style", /#template_#{@template.id} \{/
    assert_select ".template-grid, #admin-menu", count: 0
  end

  test "the list reads the templates with a single query" do
    3.times { |n| @site.templates.create!(name: "Template #{n}", layout: %({% format "f#{n}" %}{% endformat %})) }

    assert_queries_match(/"templates"/, count: 1) { get exposit_admin.templates_path }
    assert_select "li[id^=template_]", 4
  end

  test "the list warns when no template is active, and says when there are none" do
    get exposit_admin.templates_path
    assert_select "p.text-danger", /No template is active/

    @template.destroy!
    get exposit_admin.templates_path
    assert_select "p", /No templates yet/
    assert_select "p.text-danger", count: 0
    assert_select "a[href=?]", exposit_admin.new_template_path
  end

  test "activating replaces the active template and keeps it selected" do
    @template.update!(active: true)
    other = @site.templates.create!(name: "Other")
    patch exposit_admin.activate_template_path(other)

    assert_redirected_to exposit_admin.template_path(other)
    assert_equal other, @site.templates.active
    assert_not @template.reload.active?
    follow_redirect!
    assert_select "[role=status]", '"Other" is now the active template.'
    assert_select "li#template_#{other.id}.template-box--active"
    assert_select "article span.rounded-full", "Active"
  end

  test "a template that isn't valid can't be activated" do
    @template.update_columns(layout: "{% if %}")
    patch exposit_admin.activate_template_path(@template)

    assert_not @template.reload.active?
    follow_redirect!
    assert_select "[role=alert]", /can't be activated/
    assert_select "article h1", "Default"
  end

  test "another site's template can't be activated" do
    other = create_site(domain: "other.example.com").templates.create!(name: "Theirs")
    patch exposit_admin.activate_template_path(other)

    assert_response :not_found
    assert_not other.reload.active?
  end

  test "only the list's own page is marked as such, and a template links back to it" do
    get exposit_admin.templates_path
    assert_select "[data-split-index]", 1

    get exposit_admin.template_path(@template)
    assert_select "[data-split-index]", 0
    assert_select "a.node-split__back[href=?]", exposit_admin.templates_path, "← templates"
  end

  test "the editor starts with the code and can switch to the preview" do
    get exposit_admin.edit_template_path(@template)

    assert_select ".template-editor[data-view=code]" do
      assert_select "button[data-template-editor-view-param=code][aria-pressed=true]", "code"
      assert_select "button[data-template-editor-view-param=preview][aria-pressed=false]", "preview"
    end
  end
end
