module Template::MediaFilters
  MAX_DIMENSION = 4000
  FORMATS = %w[ webp avif jpg png ].freeze
  DEFAULT_QUALITY = 85
  # At 85 a WebP can be bigger than the JPG.
  DEFAULT_WEBP_QUALITY = 80
  ANIMATED_TYPES = %w[ image/gif image/webp ].freeze

  # {{ m | media_file_url: width: 800 }}
  # {{ m | media_file_url: width: 400, height: 400, crop: true, format: "webp", quality: 70 }}
  def media_file_url(input, options = {})
    return unless input.is_a?(Media::Drop)
    options = {} unless options.is_a?(Hash)

    media = input.media
    width, height = options.values_at("width", "height").map { integer(_1)&.clamp(1, MAX_DIMENSION) }
    format = options["format"] if FORMATS.include?(options["format"])
    quality = integer(options["quality"])&.clamp(1, 100)
    return media.path unless media.file.variable? && (width || height || format || quality)
    # Encoding a WebP again at the same size would only lose quality.
    return media.path if format == "webp" && media.mime_type == "image/webp" && !(width || height || quality)

    animated = format == "webp" && ANIMATED_TYPES.include?(media.mime_type)
    transformations = {}
    # Active Storage loads the first frame only; WebP can hold them all.
    transformations[:loader] = { n: -1 } if animated
    if options["crop"] && width && height
      transformations[animated ? :resize_frames_to_fill : :resize_to_fill] = [ width, height ]
    elsif width || height
      transformations[:resize_to_limit] = [ width, height ]
    end
    transformations[:format] = format if format
    transformations[:saver] = { quality: quality || (format == "webp" ? DEFAULT_WEBP_QUALITY : DEFAULT_QUALITY) }
    variant_path(media.file.variant(transformations), converted: format.present?)
  end

  private
    # Active Storage's own path always ends in the uploaded file's name, "photo.jpg" even for a WebP.
    def variant_path(variant, converted:)
      routes = Rails.application.routes.url_helpers
      return routes.rails_storage_proxy_path(variant, only_path: true) unless converted

      signed_id = variant.blob.signed_id(expires_in: ActiveStorage.urls_expire_in)
      routes.rails_blob_representation_proxy_path(signed_id, variant.variation.key, variant.filename, only_path: true)
    end

    def integer(value)
      Integer(value.to_s, exception: false) if value.present?
    end
end
