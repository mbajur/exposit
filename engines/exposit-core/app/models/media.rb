class Media < Exposit::Record
  IMAGE_TYPES = %w[ image/jpeg image/png image/gif image/webp image/avif image/heic ].freeze
  VIDEO_TYPES = %w[ video/mp4 video/quicktime video/webm ].freeze

  MAX_IMAGE_SIZE = 50.megabytes
  MAX_VIDEO_SIZE = 1.gigabyte

  has_one_attached :file do |attachable|
    attachable.variant :thumbnail, resize_to_limit: [ nil, 128 ], preprocessed: :image?
  end
  has_many :item_media, dependent: :destroy

  validates :file, presence: true
  validate :file_type_and_size, if: -> { file.attached? }

  # Analyze inline instead of in AnalyzeJob so dimensions are there when the response renders.
  # Must come after has_one_attached, whose after_commit does the upload.
  after_commit :analyze_file, on: %i[ create update ], if: -> { file.attached? && !file.analyzed? }

  delegate :content_type, :byte_size, to: :file, allow_nil: true
  alias_method :mime_type, :content_type
  alias_method :size, :byte_size

  def original_filename
    file.filename.to_s if file.attached?
  end

  def image? = IMAGE_TYPES.include?(mime_type)
  def video? = VIDEO_TYPES.include?(mime_type)

  def width    = file.metadata["width"]&.round
  def height   = file.metadata["height"]&.round
  def duration = file.metadata["duration"]

  def path
    Rails.application.routes.url_helpers.rails_storage_proxy_path(file, only_path: true)
  end

  def thumbnail_path
    representation = file.variable? ? file.variant(:thumbnail) : file
    Rails.application.routes.url_helpers.rails_storage_proxy_path(representation, only_path: true)
  end

  def to_liquid
    {
      "id" => id,
      "url" => path,
      "type" => image? ? "image" : "video",
      "mime_type" => mime_type,
      "filename" => original_filename,
      "size" => size,
      "width" => width,
      "height" => height,
      "duration" => duration
    }
  end

  private
    def file_type_and_size
      if image?
        errors.add(:file, "is too large (max #{MAX_IMAGE_SIZE / 1.megabyte} MB)") if size > MAX_IMAGE_SIZE
      elsif video?
        errors.add(:file, "is too large (max #{MAX_VIDEO_SIZE / 1.gigabyte} GB)") if size > MAX_VIDEO_SIZE
      else
        errors.add(:file, "type must be one of: #{(IMAGE_TYPES + VIDEO_TYPES).join(', ')}")
      end
    end

    def analyze_file
      file.analyze
    end
end
