class CreateItemMedia < ActiveRecord::Migration[8.1]
  def change
    create_table :item_media do |t|
      t.references :media, null: false, foreign_key: true, index: false # covered by the unique index below
      t.references :item, polymorphic: true, null: false, index: false
      t.integer :position, null: false # managed by the positioning gem (1-based, no gaps)

      t.timestamps
    end

    add_index :item_media, [ :item_type, :item_id, :position ], unique: true
    add_index :item_media, [ :media_id, :item_type, :item_id ], unique: true
  end
end
