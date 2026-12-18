require "test_helper"

class FrontChildrenCountTest < ActionDispatch::IntegrationTest
  LAYOUT = <<~LIQUID.freeze
    <p id="page">{{ page.children_count }}/{{ page.children.size }}</p>
    <ul>{% for node in nodes %}<li data-slug="{{ node.slug }}">{{ node.children_count }}</li>{% endfor %}</ul>
  LIQUID

  setup do
    @site = create_site
    @site.templates.create!(name: "Counts", layout: LAYOUT, active: true)
    @work = create_exhibit(@site, title: "Work", published: true)
    @info = create_exhibit(@site, title: "Info", published: true)
  end

  test "each node's children_count counts its published children" do
    create_exhibit(@site, title: "One", parent: @work, published: true)
    create_exhibit(@site, title: "Two", parent: @work, published: true)
    create_exhibit(@site, title: "Draft", parent: @work, published: false)

    get @work.path

    assert_select "#page", "2/2"
    assert_select "li[data-slug=work]", "2"
    assert_select "li[data-slug=info]", "0"
  end

  test "an unpublished page shown to a signed-in user gets its children and count" do
    @work.update!(published: false)
    create_exhibit(@site, title: "One", parent: @work, published: true)
    sign_in create_user(@site)

    get @work.path

    assert_select "#page", "1/1"
  end

  test "the number of queries doesn't grow with the number of pages" do
    create_exhibit(@site, title: "One", parent: @work, published: true)
    few = queries_for(@work.path)

    5.times { create_exhibit(@site, title: "More #{it}", parent: @info, published: true) }
    create_exhibit(@site, title: "Deep", parent: @info.children.first, published: true)
    many = queries_for(@work.path)

    assert_equal few, many
  end

  private
    def queries_for(path)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get path }
      assert_response :success
      count
    end
end
