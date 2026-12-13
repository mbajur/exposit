module Template::MediaFilters
  MAX_DIMENSION = 4000
  FORMATS = %w[ webp avif jpg png ].freeze
  DEFAULT_QUALITY = 85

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

    transformations = {}
    if width || height
      transformations[options["crop"] && width && height ? :resize_to_fill : :resize_to_limit] = [ width, height ]
    end
    transformations[:format] = format if format
    transformations[:saver] = { quality: quality || DEFAULT_QUALITY }
    Rails.application.routes.url_helpers.rails_storage_proxy_path(media.file.variant(transformations), only_path: true)
  end

  private
    def integer(value)
      Integer(value.to_s, exception: false) if value.present?
    end
end
