require "test_helper"

class AdminBlocksTest < ActionDispatch::IntegrationTest
  TURBO_STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    @site = create_site
    Current.site = @site
    @exhibit = create_exhibit(@site, title: "Exhibit")
    sign_in create_user(@site)
  end

  test "index lists the blocks with edit and remove buttons and a multi-file direct upload field" do
    block = create_media_block(@exhibit)

    get exposit_admin.exhibit_blocks_path(@exhibit)

    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@exhibit, :blocks)} li##{ActionView::RecordIdentifier.dom_id(block)}"
    assert_select "a[href=?]", exposit_admin.edit_exhibit_block_path(@exhibit, block)
    assert_select "form[action=?] input[name=_method][value=delete]", exposit_admin.exhibit_block_path(@exhibit, block)
    assert_select "form[data-controller=media-upload] input[type=file][multiple][data-direct-upload-url]"
  end

  test "index ends the block list with an add block tile offering media and text" do
    create_media_block(@exhibit)
    get exposit_admin.exhibit_blocks_path(@exhibit)

    tile = ActionView::RecordIdentifier.dom_id(@exhibit, :add_block)
    assert_select "##{ActionView::RecordIdentifier.dom_id(@exhibit, :blocks)} > li:last-child##{tile}"
    assert_select "##{tile} label[for=?]", ActionView::RecordIdentifier.dom_id(@exhibit, :media_upload_file)
    assert_select "input[type=file][multiple][id=?]", ActionView::RecordIdentifier.dom_id(@exhibit, :media_upload_file)
    assert_select "##{tile} a[href=?]", exposit_admin.new_exhibit_block_path(@exhibit, type: "Text")
  end

  test "a direct-uploaded file becomes a block, answered with a turbo stream for its queue row" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("pixel.png").open, filename: "pixel.png", content_type: "image/png")

    assert_difference -> { @exhibit.blocks.count }, 1 do
      post exposit_admin.exhibit_blocks_path(@exhibit), headers: TURBO_STREAM,
        params: { media: { file: blob.signed_id }, upload_id: "upload_1_1" }
    end

    assert_response :created
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action=before][target=?]", ActionView::RecordIdentifier.dom_id(@exhibit, :add_block)
    assert_select "turbo-stream[action=remove][target=upload_1_1]"
    assert_equal blob, @exhibit.blocks.last.media.file.blob
  end

  test "a rejected upload replaces its queue row with the error" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("notes.txt").open, filename: "notes.txt", content_type: "text/plain")

    assert_no_difference -> { Block.count } do
      post exposit_admin.exhibit_blocks_path(@exhibit), headers: TURBO_STREAM,
        params: { media: { file: blob.signed_id }, upload_id: "upload_1_2" }
    end

    assert_response :unprocessable_content
    assert_select "turbo-stream[action=replace][target=upload_1_2] template li[data-state=failed]" do
      assert_select ".media-upload-item__name", "notes.txt"
      assert_select ".media-upload-item__status", /File type must be one of/
    end
  end

  test "an upload_id that isn't a queue row id is ignored" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("pixel.png").open, filename: "pixel.png", content_type: "image/png")

    post exposit_admin.exhibit_blocks_path(@exhibit), headers: TURBO_STREAM,
      params: { media: { file: blob.signed_id }, upload_id: "<script>" }

    assert_response :created
    assert_select "turbo-stream[action=before]", count: 1
    assert_select "turbo-stream[action=remove]", count: 0
  end

  test "a text block submitted by Turbo is created and redirects back to the blocks" do
    assert_difference -> { @exhibit.blocks.count }, 1 do
      post exposit_admin.exhibit_blocks_path(@exhibit), params: { text: { body: "<p>Hello</p>" } },
        headers: { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }
    end

    assert_redirected_to exposit_admin.exhibit_blocks_path(@exhibit)
    assert_equal "Hello", @exhibit.blocks.last.text.body.to_plain_text
  end

  test "a plain form upload redirects back to the blocks" do
    post exposit_admin.exhibit_blocks_path(@exhibit), params: { media: { file: uploaded("pixel.png", "image/png") } }

    assert_redirected_to exposit_admin.exhibit_blocks_path(@exhibit)
    assert_equal 1, @exhibit.blocks.count
  end

  test "edit shows the media form: title and description, preview and file replacement on the side" do
    block = create_media_block(@exhibit)

    get exposit_admin.edit_exhibit_block_path(@exhibit, block)

    assert_response :success
    assert_select "form[action=?][enctype='multipart/form-data']", exposit_admin.exhibit_block_path(@exhibit, block) do
      assert_select "input[name='media[title]']"
      assert_select "lexxy-editor[name='media[description]']"
      assert_select ".xs\\:w-64 figure"
      assert_select ".xs\\:w-64 input[type=file][name='media[file]']"
    end
  end

  test "update saves the title and rich text description" do
    block = create_media_block(@exhibit)

    patch exposit_admin.exhibit_block_path(@exhibit, block),
      params: { media: { title: "Dust", description: "<p>A <strong>dusty</strong> photo</p>" } }

    assert_redirected_to exposit_admin.exhibit_blocks_path(@exhibit)
    media = block.media.reload
    assert_equal "Dust", media.title
    assert_equal "A dusty photo", media.description.to_plain_text
  end

  test "update replaces the file" do
    block = create_media_block(@exhibit)

    patch exposit_admin.exhibit_block_path(@exhibit, block), params: { media: { file: uploaded("other.png", "image/png") } }

    assert_redirected_to exposit_admin.exhibit_blocks_path(@exhibit)
    assert_equal "other.png", block.media.reload.original_filename
  end

  test "a rejected replacement keeps the stored file and previews it" do
    block = create_media_block(@exhibit)

    patch exposit_admin.exhibit_block_path(@exhibit, block),
      params: { media: { title: "New title", file: uploaded("notes.txt", "text/plain") } }

    assert_response :unprocessable_content
    assert_select "[role=alert]", /File type must be one of/
    assert_select "figure[title^='pixel.png']"
    assert_equal "pixel.png", block.media.reload.original_filename
    assert_nil block.media.title
  end

  test "move repositions a block" do
    first = create_media_block(@exhibit)
    second = create_media_block(@exhibit, file: "other.png")

    # As sortable_controller.js sends it: the position as a JSON string.
    patch exposit_admin.move_exhibit_block_path(@exhibit, second), params: { position: { after: nil }.to_json }, as: :json

    assert_response :no_content
    assert_equal [ second, first ], @exhibit.blocks.reload.to_a
  end

  test "destroy removes the block and its media" do
    block = create_media_block(@exhibit)

    assert_difference -> { Media.count }, -1 do
      delete exposit_admin.exhibit_block_path(@exhibit, block)
    end

    assert_redirected_to exposit_admin.exhibit_blocks_path(@exhibit)
  end

  test "links have blocks too" do
    link = create_link(@site)
    block = create_media_block(link)

    get exposit_admin.edit_link_block_path(link, block)

    assert_response :success
  end

  test "another site's nodes aren't reachable" do
    other_site = create_site(domain: "other.example.com")
    other_exhibit = create_exhibit(other_site)

    get exposit_admin.exhibit_blocks_path(other_exhibit)

    assert_response :not_found
  end

  test "signed out users are sent to sign in" do
    sign_out :user

    get exposit_admin.exhibit_blocks_path(@exhibit)

    assert_redirected_to exposit_admin.new_user_session_path
  end

  test "the blocks can be reordered with a finger, and edited and removed from a menu" do
    block = create_media_block(@exhibit)

    get exposit_admin.exhibit_blocks_path(@exhibit)

    assert_select "[data-controller=sortable][data-sortable-touch-value=true] ##{ActionView::RecordIdentifier.dom_id(block)}" do
      assert_select "button[aria-haspopup=dialog][aria-label=?]", "Actions for pixel.png"
      assert_select "dialog a[href=?]", exposit_admin.edit_exhibit_block_path(@exhibit, block), "Edit"
      assert_select "dialog form[action=?][data-turbo-confirm]", exposit_admin.exhibit_block_path(@exhibit, block)
    end
  end
end
