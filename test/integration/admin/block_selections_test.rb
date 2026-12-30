require "test_helper"

class AdminBlockSelectionsTest < ActionDispatch::IntegrationTest
  include ActionView::RecordIdentifier
  include ActiveJob::TestHelper

  setup do
    @site = create_site
    Current.site = @site
    @exhibit = create_exhibit(@site, title: "Exhibit")
    @first, @second, @third = Array.new(3) { create_media_block(@exhibit) }
    sign_in create_user(@site)
  end

  test "the block list knows where to get the menu, and which blocks can be selected" do
    get exposit_admin.exhibit_blocks_path(@exhibit)

    assert_select "[data-controller=block-selection][data-block-selection-url-value=?]", exposit_admin.exhibit_block_selection_path(@exhibit) do
      assert_select "li[data-block-selection-target=item]", 3
      assert_select "li##{dom_id(@first)}[data-block-selection-target=item][data-sortable-id='#{@first.id}']"
      assert_select "[data-block-selection-target=bar][hidden]", 1
      assert_select "template[data-block-selection-target=placeholder] turbo-frame#block_selection", 1
      assert_select "template[data-block-selection-target=error]", /Couldn't load the menu/
    end
  end

  test "the menu has the number of selected blocks, a way to clear them and a confirmed removal" do
    get menu_path(@first, @third)

    assert_response :success
    assert_no_match "<html", response.body
    assert_select "turbo-frame#block_selection[target=_top]" do
      assert_select "span", "2 selected"
      assert_select "button[data-action='block-selection#clear']", "Clear"
      assert_select "form[action=?][data-turbo-confirm='Remove 2 blocks?']", exposit_admin.exhibit_block_selection_path(@exhibit) do
        assert_select "input[name=_method][value=delete]"
        assert_select "input[name=ids][value=?]", ids(@first, @third)
      end
    end
  end

  test "the menu for one block" do
    get menu_path(@first)

    assert_select "form[data-turbo-confirm='Remove 1 block?']"
  end

  test "the menu leaves out blocks that aren't the node's" do
    other = create_media_block(create_exhibit(@site, title: "Other"))

    get menu_path(@first, other)

    assert_select "span", "1 selected"
    assert_select "input[name=ids][value=?]", ids(@first)
  end

  test "the menu for no blocks has no actions" do
    [ nil, "", "0", "nope" ].each do |ids|
      get exposit_admin.exhibit_block_selection_path(@exhibit, ids: ids)

      assert_response :success
      assert_select "turbo-frame#block_selection span", "0 selected"
      assert_select "form", 0
    end
  end

  test "removes the selected blocks with their media and files, and closes the gaps" do
    text = @exhibit.blocks.create!(blockable: Text.new(body: "<p>Hello</p>"))
    blobs = [ @first, @third ].map { it.media.file.blob }

    perform_enqueued_jobs do
      assert_difference -> { Media.count } => -2, -> { Text.count } => -1, -> { ActiveStorage::Attachment.count } => -2 do
        delete_blocks @first, @third, text
      end
    end

    assert_redirected_to exposit_admin.exhibit_blocks_path(@exhibit)
    assert_equal "3 blocks successfully removed.", flash[:notice]
    assert_equal [ [ @second.id, 1 ] ], @exhibit.blocks.reload.pluck(:id, :position)
    assert_equal 1, @exhibit.reload.blocks_count
    blobs.each { assert_not ActiveStorage::Blob.exists?(it.id) }
  end

  test "removes all or none" do
    failing = @second.id
    Block.before_destroy(:fail_for_test, prepend: true)
    Block.define_method(:fail_for_test) { throw :abort if id == failing }

    assert_no_difference [ -> { Block.count }, -> { Media.count }, -> { @exhibit.reload.blocks_count } ] do
      assert_raises(ActiveRecord::RecordNotDestroyed) { delete_blocks @first, @second, @third }
    end
  ensure
    Block.skip_callback(:destroy, :before, :fail_for_test)
    Block.remove_method(:fail_for_test)
  end

  test "blocks of other nodes and sites are never removed" do
    sibling = create_media_block(create_exhibit(@site, title: "Sibling"))
    foreign = create_media_block(create_exhibit(create_site(domain: "other.example.com")))

    assert_difference -> { Block.count }, -1 do
      delete_blocks @first, sibling, foreign
    end

    assert_not Block.exists?(@first.id)
    assert_equal "1 block successfully removed.", flash[:notice]

    assert_no_difference -> { Block.count } do
      delete_blocks sibling, foreign
    end
    assert_equal "No blocks were removed.", flash[:alert]
  end

  test "blocks that are already gone are skipped" do
    @first.destroy!

    assert_difference -> { Block.count }, -1 do
      delete_blocks @first, @second
    end
    assert_equal [ @third ], @exhibit.blocks.reload.to_a
  end

  test "without valid ids nothing is removed" do
    [ {}, { ids: "" }, { ids: "#{@first.id}x, all" }, { ids: { "0" => @first.id } } ].each do |params|
      assert_no_difference -> { Block.count }, params.inspect do
        delete exposit_admin.exhibit_block_selection_path(@exhibit), params: params
      end
      assert_redirected_to exposit_admin.exhibit_blocks_path(@exhibit)
      assert_equal "No blocks were removed.", flash[:alert]
    end
  end

  test "another site's nodes have no menu here" do
    exhibit = create_exhibit(create_site(domain: "other.example.com"))

    get exposit_admin.exhibit_block_selection_path(exhibit, ids: create_media_block(exhibit).id)

    assert_response :not_found
  end

  test "another site's blocks can't be removed through their own node" do
    exhibit = create_exhibit(create_site(domain: "other.example.com"))
    block = create_media_block(exhibit)

    assert_no_difference -> { Block.count } do
      delete exposit_admin.exhibit_block_selection_path(exhibit), params: { ids: block.id }
    end

    assert_response :not_found
  end

  test "signed out users are sent to sign in" do
    sign_out :user

    get menu_path(@first)
    assert_redirected_to exposit_admin.new_user_session_path

    assert_no_difference -> { Block.count } do
      delete_blocks @first
    end
    assert_redirected_to exposit_admin.new_user_session_path
  end

  test "links have a menu too" do
    link = create_link(@site)
    block = create_media_block(link)

    get exposit_admin.link_block_selection_path(link, ids: block.id)

    assert_select "form[action=?]", exposit_admin.link_block_selection_path(link)
  end

  private
    def ids(*blocks) = blocks.map(&:id).join(",")

    def menu_path(*blocks) = exposit_admin.exhibit_block_selection_path(@exhibit, ids: ids(*blocks))

    def delete_blocks(*blocks)
      delete exposit_admin.exhibit_block_selection_path(@exhibit), params: { ids: ids(*blocks) }
    end
end
