# A node lives at its own slug (as before) or at the root of the site, so paths can repeat within one.
class AddMountToNodes < ActiveRecord::Migration[8.1]
  def up
    add_column :nodes, :mount, :string, null: false, default: "slug"
    remove_index :nodes, %i[ site_id materialized_path ]
    add_index :nodes, %i[ site_id materialized_path ]
  end

  # Every node goes back to its slug-based path, which makes the paths unique again.
  def down
    execute <<~SQL
      WITH RECURSIVE paths (id, path) AS (
        SELECT id, '/' || slug FROM nodes WHERE parent_id IS NULL
        UNION ALL
        SELECT nodes.id, paths.path || '/' || nodes.slug FROM nodes JOIN paths ON nodes.parent_id = paths.id
      )
      UPDATE nodes SET materialized_path = (SELECT path FROM paths WHERE paths.id = nodes.id)
    SQL
    remove_index :nodes, %i[ site_id materialized_path ]
    add_index :nodes, %i[ site_id materialized_path ], unique: true
    # Not remove_column, which rebuilds the table on SQLite while blocks reference it.
    execute "ALTER TABLE nodes DROP COLUMN mount"
  end
end
