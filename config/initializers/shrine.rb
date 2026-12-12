require "shrine"
require "shrine/storage/file_system"

# Uploaded files live under storage/ (the persistent Kamal volume in production)
# and are served through Shrine's download endpoint mounted at /uploads.
uploads_root = Rails.env.test? ? Rails.root.join("tmp/storage/uploads") : Rails.root.join("storage/uploads")

Shrine.storages = {
  cache: Shrine::Storage::FileSystem.new(uploads_root, prefix: "cache"), # temporary, pre-save
  store: Shrine::Storage::FileSystem.new(uploads_root, prefix: "store")  # permanent
}

Shrine.plugin :activerecord              # attachment callbacks on models
Shrine.plugin :cached_attachment_data    # keep cached file across form redisplays
Shrine.plugin :restore_cached_data       # re-extract metadata when assigning cached files
Shrine.plugin :determine_mime_type, analyzer: :marcel
Shrine.plugin :validation_helpers
Shrine.plugin :pretty_location           # store/<model>/<id>/<attachment>/<file>
# Serve files via signed URLs: use `uploaded_file.download_url` (not `#url`) in views.
Shrine.plugin :download_endpoint,
  prefix: "uploads",
  secret_key: Rails.application.key_generator.generate_key("shrine/download_endpoint")
Shrine.logger = Rails.logger
Shrine.plugin :instrumentation, notifications: ActiveSupport::Notifications
