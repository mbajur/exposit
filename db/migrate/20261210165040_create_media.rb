class CreateMedia < ActiveRecord::Migration[8.1]
  def change
    create_table :media do |t|
      # Shrine attachment: storage, id and all extracted metadata
      # (filename, size, mime_type, width, height, duration, ...).
      t.json :file_data, null: false

      t.timestamps
    end
  end
end
