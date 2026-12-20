# A downloadable file in the tree. Named FileNode because File is Ruby's; it's "File" everywhere
# a person or a template sees it (admin labels, routes, liquid's node.type).
class FileNode < Node
  include HasBlocks

  MAX_SIZE = 1.gigabyte

  has_one_attached :file

  validate :file_size, if: -> { file.attached? }

  # Declared after has_one_attached, so the flag is cleared once the attachment is saved.
  before_save -> { @saving = true }, prepend: true
  after_save -> { @saving = false }

  def self.model_name
    @_model_name ||= ActiveModel::Name.new(self, nil, "File")
  end

  def to_liquid
    super.merge("type" => "file", "file" => file_to_liquid)
  end

  # Node reloads itself partway through saving (nested set moves, path refreshes after a slug change),
  # and Active Storage drops an upload it hasn't stored yet on reload.
  def reload(*)
    pending = @attachment_changes if @saving
    super.tap { @attachment_changes = pending if pending }
  end

  private
    def file_to_liquid
      return unless file.attached?

      {
        "url" => Rails.application.routes.url_helpers.rails_storage_proxy_path(file, only_path: true),
        "filename" => file.filename.to_s,
        "mime_type" => file.content_type,
        "size" => file.byte_size
      }
    end

    def file_size
      errors.add(:file, "is too large (max #{MAX_SIZE / 1.gigabyte} GB)") if file.byte_size > MAX_SIZE
    end
end
