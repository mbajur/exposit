class Media < ApplicationRecord
  include MediaUploader::Attachment(:file)

  has_many :item_media, dependent: :destroy

  validates :file, presence: true

  delegate :mime_type, :size, :original_filename, to: :file, allow_nil: true

  def image?
    MediaUploader::IMAGE_TYPES.include?(mime_type)
  end

  def video?
    MediaUploader::VIDEO_TYPES.include?(mime_type)
  end

  def width    = file&.metadata&.dig("width")
  def height   = file&.metadata&.dig("height")
  def duration = file&.metadata&.dig("duration")

  # File details for Liquid templates (string keys).
  def to_liquid
    {
      "id" => id,
      "url" => file.download_url,
      "type" => image? ? "image" : "video",
      "mime_type" => mime_type,
      "filename" => original_filename,
      "size" => size,
      "width" => width,
      "height" => height,
      "duration" => duration
    }
  end
end
