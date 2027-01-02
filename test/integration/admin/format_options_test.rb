require "test_helper"

class AdminFormatOptionsTest < ActionDispatch::IntegrationTest
  LAYOUT = <<~LIQUID.freeze
    {% format "default" %}
      {% option_text "caption", default: "Hi" %}
      {% option_rich_text "intro", default: "<p>Default <em>intro</em></p>", label: "Introduction" %}
      {% option_enum "size", "sm", "lg" %}
      {% option_bool "captions" %}
    {% endformat %}
    {{ content }}
  LIQUID

  setup do
    @site = create_site
    Current.site = @site
    @site.templates.create!(name: "Options", layout: LAYOUT, active: true)
    @exhibit = create_exhibit(@site)
    sign_in create_user(@site)
  end

  test "each option type gets its own field, holding the default" do
    get exposit_admin.edit_exhibit_options_path(@exhibit)

    assert_response :success
    assert_select "input[type=text][name='options[caption]'][value=Hi]"
    assert_select "label[for=options_intro]", "Introduction"
    assert_select "lexxy-editor#options_intro[name='options[intro]'][attachments=false]" do |(editor)|
      assert_equal "<p>Default <em>intro</em></p>", editor["value"]
    end
    assert_select "select[name='options[size]'] option", 2
    assert_select "input[type=checkbox][name='options[captions]']"
  end

  test "rich text is saved with the other options and shown in the editor again" do
    patch exposit_admin.exhibit_options_path(@exhibit),
      params: { options: { caption: "Plain", intro: "<p>A <strong>bold</strong> one</p>", size: "lg", captions: "1" } }

    assert_redirected_to exposit_admin.edit_exhibit_options_path(@exhibit)
    assert_equal({ "caption" => "Plain", "intro" => "<p>A <strong>bold</strong> one</p>", "size" => "lg", "captions" => true },
      @exhibit.reload.format_options)

    follow_redirect!
    assert_select "lexxy-editor[name='options[intro]']" do |(editor)|
      assert_equal "<p>A <strong>bold</strong> one</p>", editor["value"]
    end
  end

  test "cleared rich text stays empty rather than going back to the default" do
    @exhibit.update!(format_options: { intro: "<p>Old</p>" })

    patch exposit_admin.exhibit_options_path(@exhibit), params: { options: { intro: "" } }

    assert_equal "", @exhibit.reload.format_options["intro"]
    get exposit_admin.edit_exhibit_options_path(@exhibit)
    assert_select "lexxy-editor[name='options[intro]'][value='']"
  end

  test "submitted rich text survives another option being invalid" do
    patch exposit_admin.exhibit_options_path(@exhibit), params: { options: { intro: "<p>Unsaved</p>", size: "xl" } }

    assert_response :unprocessable_content
    assert_select "[role=alert]", /Size must be one of/
    assert_select "lexxy-editor[name='options[intro]'][value='<p>Unsaved</p>']"
    assert_empty @exhibit.reload.format_options
  end

  test "says which format and template the settings come from" do
    get exposit_admin.edit_exhibit_options_path(@exhibit)
    assert_select "p", /No format is picked for this page, so it uses the default format\s+of the active template, Options\./
    assert_select "p a[href='#{exposit_admin.edit_template_path(@site.templates.active)}']", "Options"

    @exhibit.update!(format_key: "default")
    get exposit_admin.edit_exhibit_options_path(@exhibit)
    assert_select "p", /This page uses the default format/

    @exhibit.update!(format_key: "gone")
    get exposit_admin.edit_exhibit_options_path(@exhibit)
    assert_select "p", /doesn't define the gone format picked for this page, so it uses the default format/
  end

  test "says so when the format has no settings" do
    @site.templates.active.update!(layout: '{% format "default" %}{% endformat %}{{ content }}')

    get exposit_admin.edit_exhibit_options_path(@exhibit)
    assert_select "p", /The format doesn't define any settings/
    assert_select "form[action='#{exposit_admin.exhibit_options_path(@exhibit)}']", 0
  end
end
