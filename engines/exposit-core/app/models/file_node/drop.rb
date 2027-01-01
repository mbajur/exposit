class FileNode::Drop < Node::Drop
  self.type_fields = %w[ blocks blocks_count cover file ]

  def type = "file"

  def file
    return @file if defined?(@file)

    @file = file_fields(node_with(:file).file)
  end

  private
    def file_fields(file)
      return unless file.attached?

      {
        "url" => Rails.application.routes.url_helpers.rails_storage_proxy_path(file, only_path: true),
        "filename" => file.filename.to_s,
        "mime_type" => file.content_type,
        "size" => file.byte_size
      }
    end
end
