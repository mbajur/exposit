class AddMediaCountToNodes < ActiveRecord::Migration[8.1]
  def up
    add_column :nodes, :media_count, :integer, default: 0, null: false

    execute <<~SQL
      UPDATE nodes SET media_count = (
        SELECT COUNT(*) FROM item_media WHERE item_media.item_type = 'Node' AND item_media.item_id = nodes.id
      )
    SQL
  end

  def down
    remove_column :nodes, :media_count
  end
end
