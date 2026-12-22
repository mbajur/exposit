require "test_helper"

class BlockTest < ActiveSupport::TestCase
  setup do
    @site = create_site
    Current.site = @site
    @exhibit = create_exhibit(@site)
  end

  test "to_liquid is keyed by the blockable type" do
    block = create_media_block(@exhibit, title: "A picture")

    liquid = block.to_liquid

    assert_equal "media", liquid["type"]
    assert_equal "A picture", liquid["media"].title
  end

  test "a node's to_liquid lists the blocks, each with its media" do
    create_media_block(@exhibit)
    create_media_block(@exhibit, file: "other.png")

    liquid = @exhibit.reload.to_liquid

    assert_equal %w[ media media ], liquid["blocks"].map { it["type"] }
    assert_equal %w[ pixel.png other.png ], liquid["blocks"].map { it["media"].filename }
  end

  test "a node's blocks_count counts all its blocks, without a query of its own" do
    create_media_block(@exhibit)
    @exhibit.blocks.create!(blockable: Text.new(site: @site, body: "<p>Hello</p>"))

    assert_equal 2, @exhibit.to_liquid["blocks_count"]
    assert_equal 2, @exhibit.reload.blocks_count

    node = Node.find(@exhibit.id)
    Block.preload_contents(node.blocks)
    node.description
    assert_no_queries { assert_equal 2, node.to_liquid["blocks_count"] }
    assert_equal 0, create_exhibit(@site, title: "Empty").to_liquid["blocks_count"]
  end

  test "a node's media is only in its blocks" do
    nodes = [ @exhibit, create_link(@site), FileNode.create!(site: @site, title: "CV") ]

    nodes.each do |node|
      create_media_block(node)
      liquid = node.reload.to_liquid

      assert_not_includes liquid.keys, "media"
      assert_not_includes liquid.keys, "media_count"
      assert_equal "pixel.png", liquid["blocks"].sole["media"].filename
    end
  end

  test "preload_contents loads the media with their files and descriptions" do
    create_media_block(@exhibit)

    block = Block.preload_contents(@exhibit.reload.blocks).first

    assert block.association(:blockable).loaded?
    assert block.media.association(:file_attachment).loaded?
    assert block.media.association(:rich_text_description).loaded?
  end

  test "the blockable takes the node's site" do
    media = Media.new(site: nil)
    media.file.attach(io: file_fixture("pixel.png").open, filename: "pixel.png", content_type: "image/png")

    block = @exhibit.blocks.create!(blockable: media)

    assert_equal @site, block.media.site
  end

  test "the blockable must belong to the node's site" do
    other_site = create_site(domain: "other.example.com")
    media = Media.new(site: other_site)
    media.file.attach(io: file_fixture("pixel.png").open, filename: "pixel.png", content_type: "image/png")

    block = @exhibit.blocks.new(blockable: media)

    assert_not block.valid?
    assert_includes block.errors[:blockable], "must belong to the same site as the page"
  end

  test "destroying a block destroys its media" do
    block = create_media_block(@exhibit)

    assert_difference -> { Media.count }, -1 do
      block.destroy!
    end
  end
end
