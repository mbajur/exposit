require "test_helper"

class FrontMediaFileUrlTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    Current.site = @site
    @exhibit = create_exhibit(@site, title: "Work", published: true)
  end

  test "without a format the address and the variant are what they always were" do
    media = attach(photo, "photo.jpg", "image/jpeg")

    assert_equal media.path, url(media)
    assert_equal plain_path(media, resize_to_limit: [ 20, nil ], saver: { quality: 85 }), url(media, "width: 20")
    assert_equal plain_path(media, resize_to_fill: [ 20, 20 ], saver: { quality: 85 }), url(media, "width: 20, height: 20, crop: true")
    assert_equal plain_path(media, saver: { quality: 50 }), url(media, "quality: 50")

    gif = create_media_block(@exhibit, file: "moving.gif", content_type: "image/gif").media
    assert_equal plain_path(gif, resize_to_limit: [ 20, nil ], saver: { quality: 85 }), url(gif, "width: 20")
    assert_equal plain_path(gif, resize_to_fill: [ 20, 20 ], saver: { quality: 85 }), url(gif, "width: 20, height: 20, crop: true")
  end

  test "a JPG comes out of a page as WebP, in type, name and content" do
    attach(photo, "My photo.jpg", "image/jpeg")
    src = page_image('format: "webp"')

    assert src.end_with?("/My%20photo.webp"), src
    assert_equal [ 60, 40 ], fetch_webp(src).size
    assert_match(/inline; filename="My photo.webp"/, response.headers["content-disposition"])
    assert_match(/public/, response.headers["cache-control"])
  end

  test "the format combines with the other options" do
    media = attach(photo, "photo.jpg", "image/jpeg")

    assert_equal [ 30, 20 ], webp(media, "width: 30").size
    assert_equal [ 15, 10 ], webp(media, "height: 10").size
    assert_equal [ 60, 40 ], webp(media, "width: 500").size
    assert_equal [ 20, 20 ], webp(media, "width: 20, height: 20, crop: true").size
    assert_equal [ 30, 20 ], webp(media, "width: 30, quality: 40").size
  end

  test "the quality is 80 for WebP and 85 otherwise, unless given" do
    media = attach(photo, "photo.jpg", "image/jpeg")

    assert_equal url(media, 'format: "webp", quality: 80'), url(media, 'format: "webp"')
    assert_equal url(media, 'format: "png", quality: 85'), url(media, 'format: "png"')
  end

  test "a WebP is served as uploaded, unless it's resized or compressed" do
    media = create_media_block(@exhibit, file: "icon.webp", content_type: "image/webp").media

    assert_equal media.path, url(media, 'format: "webp"')
    assert_equal [ 8, 8 ], webp(media, "width: 8").size
    assert_equal [ 16, 16 ], webp(media, "quality: 40").size
  end

  test "a PNG keeps its transparency" do
    pixels = canvas(20, 20).bandjoin(0).draw_rect([ 255, 0, 0, 255 ], 0, 0, 10, 20, fill: true)
    image = webp(attach(pixels.pngsave_buffer, "logo.png", "image/png"))

    assert image.has_alpha?
    assert_equal [ 255, 0 ], [ image.getpoint(2, 10).last, image.getpoint(17, 10).last ]
  end

  test "a JPG with rotation data comes out the right way up" do
    media = attach(photo(orientation: 6), "phone.jpg", "image/jpeg")

    { nil => [ 40, 60 ], "width: 20" => [ 20, 30 ] }.each do |options, size|
      image = webp(media, options)

      assert_equal size, image.size
      assert_equal size, image.autorot.size
      # The red left half is on top once turned.
      assert_operator image.getpoint(image.width / 2, 2).first, :>, 200
      assert_operator image.getpoint(image.width / 2, image.height - 3).first, :<, 50
    end
  end

  test "an animated GIF stays animated, also when resized or cropped" do
    media = create_media_block(@exhibit, file: "moving.gif", content_type: "image/gif").media

    { nil => [ 60, 40 ], "width: 30" => [ 30, 20 ],
      "width: 30, height: 30, crop: true" => [ 30, 30 ],
      "width: 60, height: 20, crop: true" => [ 60, 20 ],
      "width: 90, height: 80, crop: true" => [ 90, 80 ] }.each do |options, size|
      image = webp(media, options)

      assert_equal [ size.first, size.last * 3 ], image.size, options
      assert_equal [ 3, size.last, [ 70, 70, 70 ] ], [ "n-pages", "page-height", "delay" ].map { image.get(_1) }, options
    end
  end

  test "every frame of a cropped animation is cut in the same place" do
    media = create_media_block(@exhibit, file: "moving.gif", content_type: "image/gif").media
    image = webp(media, "width: 40, height: 40, crop: true, quality: 100")

    # The 10 x 20 box starts at 20, 25 and 30 of 60 across, less the 10 cut off on the left, and at 10 down.
    [ 10, 15, 20 ].each_with_index do |left, frame|
      red = ->(x, y) { image.getpoint(x, frame * 40 + y).first }

      assert_operator red.(left + 5, 20), :>, 200
      [ [ left - 4, 20 ], [ left + 13, 20 ], [ left + 5, 6 ], [ left + 5, 33 ] ].each { |x, y| assert_operator red.(x, y), :<, 60 }
    end
  end

  test "a still GIF or WebP works too" do
    { "icon.gif" => "image/gif", "icon.webp" => "image/webp" }.each do |file, type|
      media = create_media_block(@exhibit, file: file, content_type: type).media

      assert_equal [ 8, 8 ], webp(media, "width: 8").size
      assert_equal [ 8, 4 ], webp(media, "width: 8, height: 4, crop: true").size
    end
  end

  test "files that can't be converted are left as without the option" do
    media = attach(photo, "photo.jpg", "image/jpeg")

    # Media takes only images and videos now; the others could still be in a database.
    { "clip.mp4" => "video/mp4", "icon.svg" => "image/svg+xml", "song.mp3" => "audio/mpeg", "notes.txt" => "text/plain" }.each do |name, type|
      media.file.blob.update_columns(filename: name, content_type: type)
      other = Media.find(media.id)

      assert_equal type, other.mime_type
      assert_equal other.path, url(other, 'width: 10, format: "webp"')
    end

    assert_equal "", url(nil, 'format: "webp"')
  end

  test "a file missing from storage leaves the page working and is not found itself" do
    media = attach(photo, "photo.jpg", "image/jpeg")
    media.file.blob.service.delete(media.file.blob.key)

    [ page_image('format: "webp"'), url(media, "width: 10"), url(media) ].each do |src|
      get src
      assert_response :not_found
    end
  end

  test "a media whose file record is gone gives the same with and without the option" do
    media = attach(photo, "photo.jpg", "image/jpeg")
    media.file.attachment.delete
    media = Media.find(media.id)

    assert_equal url(media), url(media, 'format: "webp"')
  end

  test "an unknown format is ignored, as other bad options are" do
    media = attach(photo, "photo.jpg", "image/jpeg")

    [ '"bmp"', '"WEBP"', '"webp[Q=1]"', '"../webp"', '""', "5", "nothing" ].each do |format|
      assert_equal media.path, url(media, "format: #{format}")
      assert_equal url(media, "width: 20"), url(media, "width: 20, format: #{format}")
    end
  end

  private
    def canvas(width, height)
      Vips::Image.black(width, height, bands: 3).copy(interpretation: :srgb)
    end

    # 60 x 40, the left half red and the right half black.
    def photo(orientation: nil)
      image = canvas(60, 40).draw_rect([ 255, 0, 0 ], 0, 0, 30, 40, fill: true)
      image = image.mutate { _1.set_type!(GObject::GINT_TYPE, "orientation", orientation) } if orientation
      image.jpegsave_buffer
    end

    def attach(data, filename, content_type)
      media = Media.new(site: @site)
      media.file.attach(io: StringIO.new(data), filename: filename, content_type: content_type)
      @exhibit.blocks.create!(blockable: media).media
    end

    def plain_path(media, transformations)
      Rails.application.routes.url_helpers.rails_storage_proxy_path(media.file.variant(transformations), only_path: true)
    end

    def url(media, options = nil)
      Liquid::Template.parse("{{ media | media_file_url#{": #{options}" if options} }}", environment: Template::LIQUID, error_mode: :strict)
        .render("media" => media)
    end

    def page_image(options)
      @site.templates.create!(name: "T", active: true, layout: %(<img src="{{ page.blocks.first.media | media_file_url: #{options} }}">))
      get "/#{@exhibit.slug}"
      assert_response :success
      css_select("img").first["src"]
    end

    def webp(media, options = nil)
      fetch_webp(url(media, [ options, 'format: "webp"' ].compact.join(", ")))
    end

    # Every frame, stacked, when there's more than one.
    def fetch_webp(path)
      get path
      assert_response :success
      assert_equal "image/webp", response.media_type
      assert_equal [ "RIFF", "WEBP" ], [ response.body.byteslice(0, 4), response.body.byteslice(8, 4) ]
      Vips::Image.new_from_buffer(response.body, "", n: -1)
    end
end
