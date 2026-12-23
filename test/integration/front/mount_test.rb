require "test_helper"

class FrontMountTest < ActionDispatch::IntegrationTest
  LAYOUT = <<~LIQUID.freeze
    <h1>{{ current.id }}</h1>
    <ul>{% for node in nodes %}<li><a href="{{ node.path }}"></a>{% for child in node.children %}<a href="{{ child.path }}"></a>{% endfor %}</li>{% endfor %}</ul>
  LIQUID

  setup do
    @site = create_site
    @site.templates.create!(name: "Mounts", layout: LAYOUT, active: true)
    @info = create_exhibit(@site, title: "Info", published: true)
    @projects = create_exhibit(@site, title: "Projects", published: true)
  end

  test "/ shows the first root-mounted node, and reordering changes which" do
    get "/"
    assert_response :not_found

    @projects.update!(mount: "root")
    assert_shown @projects, "/"

    @info.update!(mount: "root")
    assert_shown @info, "/"

    @info.update!(position: :last)
    assert_shown @projects, "/"
  end

  test "tree order is depth-first by position, whatever lft says" do
    # Saved last and with the highest position, but its parent comes first in the tree.
    nested = create_exhibit(@site, title: "Nested", parent: @info, mount: "root", published: true)
    @projects.update!(mount: "root")
    assert_operator nested.reload.position, :>, @projects.reload.position
    assert_shown nested, "/"

    @projects.update!(position: :first)
    assert_operator @projects.reload.lft, :>, nested.reload.lft
    assert_shown @projects, "/"
  end

  test "the chosen home page comes before root-mounted nodes" do
    @info.update!(mount: "root")
    @projects.update!(home: true)

    assert_shown @projects, "/"
    assert_shown @projects, "/projects"

    @projects.update!(home: false)
    assert_shown @info, "/"
  end

  test "menu links follow the mount and old addresses stop working" do
    surf = create_exhibit(@site, title: "Surf", parent: @projects, published: true)
    assert_shown surf, "/projects/surf"

    @projects.update!(mount: "root")

    assert_shown surf, "/surf"
    assert_equal %w[ /info / /surf ], css_select("a").map { it["href"] }
    %w[ /projects /projects/surf ].each do |path|
      get path
      assert_response :not_found
    end
  end

  test "of colliding nodes the first in the tree is shown" do
    @projects.update!(mount: "root")
    child = create_exhibit(@site, title: "Info", parent: @projects, published: true)
    assert_equal @info.path, child.path
    assert_shown @info, "/info"

    @projects.update!(position: :first)
    assert_shown child, "/info"
  end

  test "a published node comes before an unpublished one" do
    @info.update!(mount: "root", published: false)
    assert_shown @info, "/"

    @projects.update!(mount: "root")
    assert_shown @projects, "/"

    @projects.update!(published: false)
    assert_shown @info, "/"
  end

  test "other sites' nodes never match" do
    other = create_site(domain: "other.example.com")
    create_exhibit(other, title: "Elsewhere", mount: "root", published: true)

    get "/"
    assert_response :not_found

    @projects.update!(mount: "root")
    assert_shown @projects, "/"
  end

  test "only a collision costs a query, and just one" do
    single = count_queries { get "/info" }
    @projects.update!(mount: "root")
    3.times { create_exhibit(@site, title: "Info", parent: create_exhibit(@site, title: "P#{it}", mount: "root", published: true), published: true) }

    assert_equal single + 1, count_queries { get "/info" }
  end

  private
    def assert_shown(node, path)
      get path
      assert_response :success
      assert_select "h1", node.id.to_s
    end

    def count_queries
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
      count
    end
end
