require "test_helper"

class NodeTest < ActiveSupport::TestCase
  setup do
    @site = create_site
    Current.site = @site
  end

  test "slug and path come from the title" do
    parent = create_exhibit(@site, title: "Projects")
    child = create_exhibit(@site, title: "Some Thing", parent: parent)

    assert_equal "projects", parent.slug
    assert_equal "/projects/some-thing", child.path
  end

  test "renaming a node moves its own path and every descendant's" do
    parent = create_exhibit(@site, title: "Projects")
    child = create_exhibit(@site, title: "Some Thing", parent: parent)
    grandchild = create_link(@site, title: "Deep", parent: child)

    parent.update!(title: "Work")

    assert_equal "work", parent.reload.slug
    assert_equal "/work", parent.path
    assert_equal "/work/some-thing", child.reload.path
    assert_equal "/work/some-thing/deep", grandchild.reload.path
  end

  test "renaming onto a sibling's slug gets a numbered slug" do
    create_exhibit(@site, title: "Work")
    other = create_exhibit(@site, title: "Other")

    other.update!(title: "Work")

    assert_equal "work-2", other.reload.slug
  end

  test "a title change that parameterizes to the same slug keeps it" do
    node = create_exhibit(@site, title: "Work")

    node.update!(title: "work!")

    assert_equal "work", node.reload.slug
  end

  test "a slug given with the new title wins" do
    node = create_exhibit(@site, title: "Work")

    node.update!(title: "Something else", slug: "custom")

    assert_equal "custom", node.reload.slug
    assert_equal "/custom", node.path
  end

  test "changes other than the title keep the slug" do
    node = create_exhibit(@site, title: "Work")

    node.update!(published: true)

    assert_equal "work", node.reload.slug
  end

  test "a blank slug is regenerated from the current title" do
    node = create_exhibit(@site, title: "Projects")
    node.update_columns(title: "Work")

    node.update!(slug: nil)

    assert_equal "work", node.reload.slug
  end

  test "reserved words are skipped" do
    node = create_exhibit(@site, title: "Admin")

    assert_equal "admin-2", node.slug
  end

  test "each type declares whether it has blocks and a format" do
    assert_equal({ "Exhibit" => [ true, true ], "Link" => [ true, true ], "FileNode" => [ true, false ] },
      Node.types.to_h { [ _1.name, [ _1.has_blocks?, _1.has_format? ] ] })
    assert create_exhibit(@site).has_format?
  end

  test "only homepageable types can be the home page" do
    assert_equal({ "Exhibit" => true, "Link" => false, "FileNode" => false }, Node.types.to_h { [ _1.name, _1.homepageable? ] })

    exhibit = create_exhibit(@site)
    assert exhibit.update(home: true)
    assert_equal exhibit, @site.reload.home_resource

    link = create_link(@site)
    assert_not link.update(home: true)
    assert_includes link.errors[:home], "can't be set for a link"
    assert_equal exhibit, @site.reload.home_resource

    assert_not @site.update(home_resource: link)
    assert_includes @site.errors[:home_resource], "can't be a link"
  end

  test "mounting at the root moves descendants along, and back" do
    parent = create_exhibit(@site, title: "Projects")
    child = create_exhibit(@site, title: "Surf", parent: parent)
    grandchild = create_link(@site, title: "Deep", parent: child)

    parent.update!(mount: "root")
    assert_equal %w[ / /surf /surf/deep ], paths_of(parent, child, grandchild)

    child.update!(mount: "root")
    assert_equal %w[ / / /deep ], paths_of(parent, child, grandchild)

    parent.update!(mount: "slug")
    assert_equal %w[ /projects / /deep ], paths_of(parent, child, grandchild)

    child.update!(mount: "slug")
    assert_equal %w[ /projects /projects/surf /projects/surf/deep ], paths_of(parent, child, grandchild)
  end

  test "renaming a root-mounted node leaves its descendants' paths alone" do
    parent = create_exhibit(@site, title: "Projects", mount: "root")
    child = create_exhibit(@site, title: "Surf", parent: parent)

    parent.update!(title: "Work")

    assert_equal %w[ / /surf ], paths_of(parent, child)
    assert_equal "/work", parent.slug_path
  end

  test "moving into and out of a root-mounted node refreshes the paths" do
    mounted = create_exhibit(@site, title: "Projects", mount: "root")
    other = create_exhibit(@site, title: "Info")
    child = create_exhibit(@site, title: "Surf", parent: other)
    grandchild = create_exhibit(@site, title: "Deep", parent: child)

    child.reload.update!(parent: mounted)
    assert_equal %w[ /surf /surf/deep ], paths_of(child, grandchild)

    child.reload.update!(parent: other.reload)
    assert_equal %w[ /info/surf /info/surf/deep ], paths_of(child, grandchild)
  end

  test "only homepageable types can be mounted at the root" do
    link = create_link(@site)

    assert_not link.update(mount: "root")
    assert_includes link.errors[:mount], "can't be / for a link"
    assert_not create_exhibit(@site).update(mount: "elsewhere")
  end

  test "a node knows which one is shown at its path instead" do
    first = create_exhibit(@site, title: "Surf", published: true)
    parent = create_exhibit(@site, title: "Projects", mount: "root", published: true)
    second = create_link(@site, title: "Surf", parent: parent, published: true)

    assert_equal "/surf", second.path
    assert_nil first.shadowed_by
    assert_equal first, second.shadowed_by
    assert_nil parent.shadowed_by

    @site.update!(home_resource: first)
    assert_equal first, parent.reload.shadowed_by
  end

  private
    def paths_of(*nodes)
      nodes.map { it.reload.path }
    end
end
