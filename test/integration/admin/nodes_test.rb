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
          assert_select "img[draggable=false]", 2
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
    assert_select "a[href='http://www.example.com/projects']", /Preview/

    node.update!(mount: "root")
    get exposit_admin.node_context_menu_path(node)
    assert_select "a[href='http://www.example.com/']", /Preview/
  end

  test "every tree row has a button for the menu a right-click opens" do
    nodes = [ create_exhibit(@site, title: "Projects"), create_link(@site) ]

    get exposit_admin.nodes_path

    nodes.each do |node|
      assert_select "[data-contextmenu-url='#{exposit_admin.node_context_menu_path(node)}'] button[aria-haspopup=menu][aria-label=?]", "Actions for #{node.title}"
      assert_select "[data-contextmenu-url='#{exposit_admin.node_context_menu_path(node)}'] a[data-contextmenu-target=title]", node.title
    end
    assert_select "[data-contextmenu-target=menu]", 1
  end

  test "the menu moves a node among its siblings, not past the ends" do
    parent = create_exhibit(@site, title: "Projects")
    first, middle, last = %w[ A B C ].map { create_exhibit(@site, title: it, parent: parent) }
    create_exhibit(@site, title: "After")

    { first => %w[ down ], middle => %w[ up down ], last => %w[ up ] }.each do |node, directions|
      get exposit_admin.node_context_menu_path(node)
      assert_equal directions, css_select("button[data-action='contextmenu#move']:not([disabled])").map { it["data-contextmenu-direction-param"] }, node.title
      assert_select "button[data-action='contextmenu#move']", 2
    end
  end

  test "the menu's placeholder has the same rows as the menu, for every type of node" do
    nodes = [ create_exhibit(@site), create_link(@site), FileNode.create!(site: @site, title: "CV") ]
    assert_equal Node::TYPES.sort, nodes.map(&:type).sort

    get exposit_admin.nodes_path
    rows = nodes.to_h do |node|
      assert_select "[data-contextmenu-url=?][data-contextmenu-type=?][data-contextmenu-title=?]", exposit_admin.node_context_menu_path(node), node.type, node.title
      [ node, css_select("template[data-type=#{node.type}] turbo-frame#contextmenu [data-contextmenu-placeholder][aria-hidden=true] li").map { it.text.strip } ]
    end

    rows.each do |node, placeholder|
      get exposit_admin.node_context_menu_path(node)
      assert_equal css_select("turbo-frame#contextmenu li").map { it.text.strip }, placeholder, node.type
      assert_equal css_select("turbo-frame#contextmenu li a, turbo-frame#contextmenu li button").size, placeholder.size, node.type
    end
  end

  test "moving a node to the front of its siblings keeps its parent" do
    parent = create_exhibit(@site, title: "Projects")
    first, second = %w[ A B ].map { create_exhibit(@site, title: it, parent: parent) }

    patch exposit_admin.move_node_path(second), params: { position: { after: nil }.to_json }, as: :json

    assert_response :no_content
    assert_equal parent, second.reload.parent
    assert_equal [ second, first ], @site.nodes.where(parent: parent).order(:position).to_a
  end

  # What phones go by to show either the tree or the panel (application.css).
  test "only the index is marked as the page of the tree, and the others link back to it" do
    node = create_exhibit(@site)

    get exposit_admin.nodes_path
    assert_select "turbo-frame#node_panel [data-split-index]", 1

    [ exposit_admin.edit_exhibit_path(node), exposit_admin.node_types_path, exposit_admin.new_node_path ].each do |path|
      get path
      assert_select "[data-split-index]", 0
      assert_select "a.node-split__back[data-turbo-frame=node_panel][href=?]", exposit_admin.nodes_path, "← index"
    end
  end

  private
    def mount_options
      css_select("select[name='exhibit[mount]'] option").map { [ it["value"], it.text ] }
    end
end
