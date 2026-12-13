# Leaves the old files in storage/uploads/.
class MoveMediaToActiveStorage < ActiveRecord::Migration[8.1]
  def up
    uploads_root = Rails.env.test? ? Rails.root.join("tmp/storage/uploads") : Rails.root.join("storage/uploads")

    select_all("SELECT id, file_data FROM media ORDER BY id").each do |row|
      data = JSON.parse(row["file_data"])
      path = uploads_root.join(data.fetch("storage"), data.fetch("id"))
      raise "Media ##{row["id"]}: file not found at #{path}" unless path.file?

      shrine = data.fetch("metadata", {})
      metadata = shrine.slice("width", "height", "duration").compact.merge("identified" => true, "analyzed" => true)
      metadata["video"] = true if shrine["mime_type"].to_s.start_with?("video/")

      blob = path.open("rb") do |io|
        ActiveStorage::Blob.create_and_upload!(io: io, filename: shrine["filename"].presence || path.basename.to_s,
          content_type: shrine["mime_type"], identify: shrine["mime_type"].blank?, metadata: metadata)
      end
      ActiveStorage::Attachment.create!(name: "file", record_type: "Media", record_id: row["id"], blob: blob)
    end

    remove_column :media, :file_data
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
