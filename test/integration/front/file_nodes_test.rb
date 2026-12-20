require "test_helper"

class FrontFileNodesTest < ActionDispatch::IntegrationTest
  LAYOUT = <<~LIQUID.freeze
    <ul>{% for node in nodes %}<li data-type="{{ node.type }}">{{ node.title }}|{{ node.description_text }}|{{ node.file.url }}|{{ node.file.filename }}|{{ node.file.mime_type }}|{{ node.file.size }}</li>{% endfor %}</ul>
    <p id="page">{{ page.type }}</p>
    <p id="blocks">{% for block in page.blocks %}{{ block.media.title }}{% endfor %}</p>
  LIQUID

  setup do
    @site = create_site
    @site.templates.create!(name: "Files", layout: LAYOUT, active: true)
    @file = FileNode.create!(site: @site, title: "CV", description: "<p>Latest</p>", published: true)
    @file.file.attach(io: file_fixture("notes.txt").open, filename: "notes.txt", content_type: "text/plain")
  end

  test "a file node exposes its file to liquid" do
    get @file.path

    assert_response :success
    assert_select "#page", "file"
    assert_select "li[data-type=file]", %r{\ACV\|Latest\|/rails/active_storage/.+/notes\.txt\|notes\.txt\|text/plain\|#{@file.file.byte_size}\z}
  end

  test "a file node without an upload has no file" do
    @file.file.purge

    get @file.path

    assert_select "li[data-type=file]", "CV|Latest||||"
  end

  test "a file node passes its blocks to liquid" do
    create_media_block(@file, title: "Cover")

    get @file.path

    assert_select "#blocks", "Cover"
  end
end
