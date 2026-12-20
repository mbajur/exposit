require "test_helper"

class AdminFilesTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    Current.site = @site
    sign_in create_user(@site)
  end

  test "a file node is created from the node form and gets its file on edit" do
    post exposit_admin.nodes_path, params: { node: { title: "CV", type: "FileNode" } }

    file = FileNode.last
    assert_redirected_to exposit_admin.edit_file_path(file)

    get exposit_admin.edit_file_path(file)
    assert_response :success
    assert_select "input[type=file][name='file[file]']"
    assert_select "nav a", "Media"
    assert_select "nav a", text: "Format settings", count: 0

    patch exposit_admin.file_path(file), params: { file: { title: "CV 2026", description: "<p>Latest</p>", file: uploaded("notes.txt", "text/plain"), published: "1" } }

    assert_redirected_to exposit_admin.edit_file_path(file)
    file.reload
    assert_equal "CV 2026", file.title
    assert_equal "Latest", file.description.to_plain_text
    assert_equal "notes.txt", file.file.filename.to_s
    assert file.published?

    get exposit_admin.edit_file_path(file)
    assert_select "##{ActionView::RecordIdentifier.dom_id(file, :file)} a", "notes.txt"
  end

  test "saving without a new upload keeps the current file" do
    file = FileNode.create!(site: @site, title: "CV")
    file.file.attach(io: file_fixture("notes.txt").open, filename: "notes.txt", content_type: "text/plain")

    patch exposit_admin.file_path(file), params: { file: { title: "Resume" } }

    assert_equal "notes.txt", file.reload.file.filename.to_s
    assert_equal "Resume", file.title
  end

  test "files show in the type picker and the tree" do
    FileNode.create!(site: @site, title: "CV")

    get exposit_admin.node_types_path
    assert_select "a", "File"

    get exposit_admin.nodes_path
    assert_response :success
    assert_select "a", "CV"
  end

  test "a file node takes blocks" do
    file = FileNode.create!(site: @site, title: "CV")

    post exposit_admin.file_blocks_path(file), params: { media: { file: uploaded("pixel.png", "image/png") } }

    assert_redirected_to exposit_admin.file_blocks_path(file)
    assert_equal 1, file.blocks.count

    get exposit_admin.file_blocks_path(file)
    assert_response :success
  end

  test "the tree previews the blocks of every type that has them" do
    [ create_exhibit(@site), create_link(@site), FileNode.create!(site: @site, title: "CV") ].each do |node|
      create_media_block(node)

      get exposit_admin.node_media_preview_path(node)

      assert_response :success, node.type
      assert_select "turbo-frame##{ActionView::RecordIdentifier.dom_id(node, :media_preview)} img.media-thumbnail", 1
    end
  end
end
