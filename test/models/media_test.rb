require "test_helper"

class MediaTest < ActiveSupport::TestCase
  setup do
    @site = create_site
    Current.site = @site
    @exhibit = create_exhibit(@site)
  end

  test "title and rich text description reach Liquid" do
    media = create_media_block(@exhibit, title: "Dust", description: "<p>A <em>dusty</em> photo</p>").media

    drop = media.reload.to_liquid.to_h

    assert_equal "Dust", drop["title"]
    assert_includes drop["description"], "<em>dusty</em>"
    assert_equal "A dusty photo", drop["description_text"]
  end

  test "rejects files that aren't images or videos" do
    media = Media.new(site: @site)
    media.file.attach(io: file_fixture("notes.txt").open, filename: "notes.txt", content_type: "text/plain")

    assert_not media.valid?
    assert_match "type must be one of", media.errors[:file].to_sentence
  end
end
