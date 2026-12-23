require "test_helper"

class AdminNodesTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    Current.site = @site
    sign_in create_user(@site)
  end

  test "renaming a parent in the admin moves its children's paths" do
    parent = create_exhibit(@site, title: "Projects")
    child = create_exhibit(@site, title: "When the dust settles", parent: parent)

    patch exposit_admin.exhibit_path(parent), params: { exhibit: { title: "Work" } }

    assert_redirected_to exposit_admin.edit_exhibit_path(parent)
    assert_equal "/work", parent.reload.path
    assert_equal "/work/when-the-dust-settles", child.reload.path
  end

  test "page settings offer the home page option only to homepageable types" do
    get exposit_admin.edit_node_page_settings_path(create_exhibit(@site))
    assert_select "input[type=checkbox][name='node[home]']"

    link = create_link(@site)
    get exposit_admin.edit_node_page_settings_path(link)
    assert_select "input[name='node[home]']", 0

    patch exposit_admin.node_page_settings_path(link), params: { node: { home: "1" } }
    assert_response :unprocessable_content
    assert_nil @site.reload.home_resource
  end

  test "the tree previews the blocks of every type that has them, as one link to its blocks" do
    { create_exhibit(@site) => :exhibit_blocks_path, create_link(@site) => :link_blocks_path,
      FileNode.create!(site: @site, title: "CV") => :file_blocks_path }.each do |node, blocks_path|
      2.times { create_media_block(node) }

      get exposit_admin.node_media_preview_path(node)

      assert_response :success, node.type
      assert_select "turbo-frame##{ActionView::RecordIdentifier.dom_id(node, :media_preview)}" do
        assert_select "a", 1
        assert_select "a[href=?][data-turbo-frame=node_panel][draggable=false][aria-label=?]",
          exposit_admin.public_send(blocks_path, node), "Media – #{node.title}" do
          assert_select "img.media-thumbnail[draggable=false]", 2
        end
        assert_select "[data-controller=sortable], [data-sortable-target], [data-sortable-handle]", 0
      end
    end
  end

  test "the edit form offers both addresses and saves the choice" do
    parent = create_exhibit(@site, title: "Projects")
    child = create_exhibit(@site, title: "Surf", parent: parent)

    get exposit_admin.edit_exhibit_path(child)
    assert_equal [ [ "slug", "/projects/surf" ], [ "root", "/" ] ], mount_options
    assert_select "select[name='exhibit[mount]'] option[selected]", "/projects/surf"

    patch exposit_admin.exhibit_path(parent), params: { exhibit: { mount: "root" } }
    assert_redirected_to exposit_admin.edit_exhibit_path(parent)
    assert_equal [ "/", "/surf" ], [ parent.reload.path, child.reload.path ]

    get exposit_admin.edit_exhibit_path(parent)
    assert_equal [ [ "slug", "/projects" ], [ "root", "/" ] ], mount_options
    assert_select "select[name='exhibit[mount]'] option[selected]", "/"

    get exposit_admin.edit_exhibit_path(child)
    assert_equal [ [ "slug", "/surf" ], [ "root", "/" ] ], mount_options
  end

  test "links and files aren't offered the root" do
    link = create_link(@site)
    get exposit_admin.edit_link_path(link)
    assert_select "select[name='link[mount]']", 0

    patch exposit_admin.link_path(link), params: { link: { mount: "root" } }
    assert link.reload.mounted_at_slug?

    get exposit_admin.edit_file_path(FileNode.create!(site: @site, title: "CV"))
    assert_select "select[name='file[mount]']", 0
  end

  test "the edit form names the node shown at the address instead" do
    winner = create_exhibit(@site, title: "Surf", published: true)
    parent = create_exhibit(@site, title: "Projects", mount: "root", published: true)
    shadowed = FileNode.create!(site: @site, title: "Surf", parent: parent, published: true)

    get exposit_admin.edit_file_path(shadowed)
    assert_select "small", /Surf is shown at \/surf instead of this node/ do
      assert_select "a[href=?]", exposit_admin.edit_exhibit_path(winner)
    end

    get exposit_admin.edit_exhibit_path(winner)
    assert_select "small", text: /instead of this node/, count: 0
  end

  test "the preview link follows the mount" do
    node = create_exhibit(@site, title: "Projects")
    get exposit_admin.node_context_menu_path(node)
    assert_select "a[href='/projects']", /Preview/

    node.update!(mount: "root")
    get exposit_admin.node_context_menu_path(node)
    assert_select "a[href='/']", /Preview/
  end

  private
    def mount_options
      css_select("select[name='exhibit[mount]'] option").map { [ it["value"], it.text ] }
    end
end
