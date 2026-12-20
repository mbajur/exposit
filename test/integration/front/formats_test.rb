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
end
