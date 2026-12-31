class FileNodeSerializer < NodeSerializer
  def to_h
    super.merge(
      "type" => "file",
      **blocks,
      "file" => file
    )
  end

  private
    def file
      return unless node.file.attached?

      {
        "url" => Rails.application.routes.url_helpers.rails_storage_proxy_path(node.file, only_path: true),
        "filename" => node.file.filename.to_s,
        "mime_type" => node.file.content_type,
        "size" => node.file.byte_size
      }
    end
end
