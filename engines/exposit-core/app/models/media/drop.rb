class Media::Drop < Liquid::Drop
  attr_reader :media

  def initialize(media)
    @media = media
  end

  def id        = media.id
  def url       = media.path
  def type      = media.image? ? "image" : "video"
  def mime_type = media.mime_type
  def filename  = media.original_filename
  def size      = media.size
  def width     = media.width
  def height    = media.height
  def duration  = media.duration

  def to_h
    %w[ id url type mime_type filename size width height duration ].index_with { public_send(_1) }
  end

  def as_json(*)
    to_h
  end
end
