require "test_helper"

class FrontFormatsTest < ActionDispatch::IntegrationTest
  LAYOUT = <<~LIQUID.freeze
    {% format "default" %}default:{{ page.title }}{% endformat %}
    {% format "list" %}list:{{ page.title }}{% endformat %}
    <main>{{ content }}</main>
  LIQUID

  setup do
    @site = create_site
    @site.templates.create!(name: "Formats", layout: LAYOUT, active: true)
  end

  test "every type with a format renders through it" do
    link = create_link(@site, title: "Shop", format_key: "list", published: true)

    get link.path

    assert_select "main", "list:Shop"
  end

  test "a type without a format renders just the layout" do
    file = FileNode.create!(site: @site, title: "CV", published: true)

    get file.path

    assert_select "main", ""
  end

  test "rich text options render like text blocks, sanitized the same way" do
    body = %(<p onclick="x()">Hello <strong>world</strong><script>alert(1)</script></p>)
    use_layout <<~LIQUID
      {% format "default" %}{% option_rich_text "intro" %}<div id="option">{{ options.intro }}</div><div id="block">{{ page.blocks.first.text.body }}</div>{% endformat %}
      {{ content }}
    LIQUID
    exhibit = create_exhibit(@site, title: "Work", published: true, format_options: { intro: body })
    exhibit.blocks.create!(blockable: Text.new(site: @site, body: body))

    get exhibit.path

    assert_select "#option > .lexxy-content strong", "world"
    assert_select "#option script, #option [onclick]", count: 0
    assert_equal css_select("#block").inner_html, css_select("#option").inner_html
  end

  test "rich text options fall back to their default, and are blank once cleared" do
    use_layout <<~LIQUID
      {% format "default" %}{% option_rich_text "intro", default: "<p>Default <em>intro</em></p>" %}{% if options.intro != blank %}<div id="intro">{{ options.intro }}</div>{% endif %}{% endformat %}
      {{ content }}
    LIQUID
    exhibit = create_exhibit(@site, title: "Work", published: true)

    get exhibit.path
    assert_select "#intro .lexxy-content em", "intro"

    exhibit.update!(format_options: { intro: "" })
    get exhibit.path
    assert_select "#intro", count: 0
  end

  test "text, enum and bool options come out as they are" do
    use_layout <<~LIQUID
      {% format "default" %}{% option_text "caption" %}{% option_enum "size", "sm", "lg" %}{% option_bool "wide" %}{{ options.caption }}|{{ options.size }}|{% if options.wide %}wide{% endif %}{% endformat %}
      <main>{{ content }}</main>
    LIQUID
    exhibit = create_exhibit(@site, title: "Work", published: true, format_options: { caption: "Hi", size: "lg", wide: true })

    get exhibit.path

    assert_select "main", "Hi|lg|wide"
  end

  private
    def use_layout(layout)
      @site.templates.active.update!(layout: layout)
    end
end
