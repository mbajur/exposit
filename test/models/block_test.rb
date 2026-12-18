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

  test "blocks_to_liquid lists the blocks and their media" do
    create_media_block(@exhibit)
    create_media_block(@exhibit, file: "other.png")

    liquid = @exhibit.reload.blocks_to_liquid

    assert_equal %w[ media media ], liquid["blocks"].map { it["type"] }
    assert_equal %w[ pixel.png other.png ], liquid["media"].map(&:filename)
    assert_equal 2, liquid["media_count"]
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
