# Nodes get ordered blocks; a block delegates to its content (only Media for now).
# Existing media isn't carried over: it's deleted along with item_media.
class ReplaceItemMediaWithBlocks < ActiveRecord::Migration[8.1]
  def up
    create_table :blocks do |t|
      t.references :node, null: false, foreign_key: true, index: false
      t.integer :position, null: false
      t.string :blockable_type, null: false
      t.bigint :blockable_id, null: false
      t.timestamps
    end
    add_index :blocks, %i[ node_id position ], unique: true
    add_index :blocks, %i[ blockable_type blockable_id ], unique: true

    drop_table :item_media
    execute "DELETE FROM active_storage_attachments WHERE record_type = 'Media'"
    execute "DELETE FROM media"

    rename_column :nodes, :media_count, :blocks_count
    execute "UPDATE nodes SET blocks_count = 0"
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "media placement isn't restored"
  end
end
