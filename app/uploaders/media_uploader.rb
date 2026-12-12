require "open3"

class MediaUploader < Shrine
  IMAGE_TYPES = %w[ image/jpeg image/png image/gif image/webp image/avif image/heic ].freeze
  VIDEO_TYPES = %w[ video/mp4 video/quicktime video/webm ].freeze

  MAX_IMAGE_SIZE = 50.megabytes
  MAX_VIDEO_SIZE = 1.gigabyte

  plugin :add_metadata

  # Images: dimensions via libvips.
  add_metadata do |io, metadata:, **|
    next unless IMAGE_TYPES.include?(metadata["mime_type"])

    Shrine.with_file(io) do |file|
      image = Vips::Image.new_from_file(file.path, access: :sequential)
      { "width" => image.width, "height" => image.height }
    end
  rescue Vips::Error => e
    Rails.logger.warn("MediaUploader: could not read image dimensions: #{e.message}")
    nil
  end

  # Videos: dimensions, duration and codecs via ffprobe.
  add_metadata do |io, metadata:, **|
    next unless VIDEO_TYPES.include?(metadata["mime_type"])

    Shrine.with_file(io) { |file| MediaUploader.probe_video(file.path) }
  end

  Attacher.validate do
    validate_mime_type IMAGE_TYPES + VIDEO_TYPES

    if IMAGE_TYPES.include?(file.mime_type)
      validate_max_size MAX_IMAGE_SIZE
    elsif VIDEO_TYPES.include?(file.mime_type)
      validate_max_size MAX_VIDEO_SIZE
    end
  end

  def self.probe_video(path)
    output, status = Open3.capture2(
      "ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", path
    )
    return unless status.success?

    probe = JSON.parse(output)
    video = probe["streams"]&.find { |s| s["codec_type"] == "video" }
    audio = probe["streams"]&.find { |s| s["codec_type"] == "audio" }
    return unless video

    width, height = video.values_at("width", "height")
    # Phone videos are often stored landscape with a rotation flag; report displayed size.
    rotation = video["side_data_list"]&.filter_map { |d| d["rotation"] }&.first || video.dig("tags", "rotate")
    width, height = height, width if rotation.to_i.abs % 180 == 90

    {
      "width" => width,
      "height" => height,
      "duration" => probe.dig("format", "duration")&.to_f,
      "video_codec" => video["codec_name"],
      "audio_codec" => audio&.dig("codec_name"),
      "frame_rate" => frame_rate(video["avg_frame_rate"])
    }.compact
  rescue Errno::ENOENT, JSON::ParserError => e
    Rails.logger.warn("MediaUploader: could not probe video: #{e.message}")
    nil
  end

  def self.frame_rate(value)
    num, den = value.to_s.split("/").map(&:to_f)
    (num / den).round(3) if num && den&.positive?
  end
  private_class_method :frame_rate
end
