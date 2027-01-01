class Media::Drop < Liquid::Drop
  attr_reader :media

  # loaded_with are the media whose descriptions are loaded together with this one's, if they aren't yet.
  def initialize(media, loaded_with: [ media ])
    @media = media
    @loaded_with = loaded_with
  end

  def id               = media.id
  def url              = media.path
  def type             = media.image? ? "image" : "video"
  def mime_type        = media.mime_type
  def filename         = media.original_filename
  def title            = media.title
  def description      = rich_text_description.to_s
  def description_text = rich_text_description.to_plain_text
  def size             = media.size
  def width            = media.width
  def height           = media.height
  def duration         = media.duration

  def to_h
    %w[ id url type mime_type filename title description description_text size width height duration ].index_with { public_send(_1) }
  end

  def as_json(*)
    to_h
  end

  private
    def rich_text_description
      ActiveRecord::Associations::Preloader.new(records: @loaded_with, associations: :rich_text_description).call
      media.description
    end
end
