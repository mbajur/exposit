# The settings singleton becomes the first site and everything existing is moved into it.
# Its domain comes from EXPOSIT_DOMAIN (set it before migrating production), else "localhost".
class ReplaceSettingsWithSites < ActiveRecord::Migration[8.1]
  OWNED = %i[ nodes media templates users ].freeze

  def up
    remove_check_constraint :settings, name: "settings_singleton"
    rename_table :settings, :sites
    rename_index :sites, "index_settings_on_home_resource", "index_sites_on_home_resource"

    add_column :sites, :domain, :string
    execute <<~SQL
      INSERT INTO sites (custom, private_site, created_at, updated_at)
      SELECT '{}', FALSE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP WHERE NOT EXISTS (SELECT 1 FROM sites)
    SQL
    site_id = select_value("SELECT MIN(id) FROM sites")
    execute "UPDATE sites SET domain = #{quote(ENV.fetch('EXPOSIT_DOMAIN', 'localhost').strip.downcase)}"
    change_column_null :sites, :domain, false
    add_index :sites, :domain, unique: true

    OWNED.each do |table|
      add_reference table, :site, foreign_key: true, index: table == :media
      execute "UPDATE #{quote_table_name(table)} SET site_id = #{Integer(site_id)}"
      change_column_null table, :site_id, false
    end

    remove_index :nodes, :materialized_path
    add_index :nodes, %i[ site_id materialized_path ], unique: true
    remove_index :nodes, :position
    add_index :nodes, %i[ site_id position ], unique: true

    remove_index :templates, :name
    add_index :templates, %i[ site_id name ], unique: true
    remove_index :templates, name: "index_templates_on_single_active"
    add_index :templates, :site_id, unique: true, where: "active", name: "index_templates_on_single_active_per_site"

    remove_index :users, :email
    add_index :users, %i[ site_id email ], unique: true
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "more than one site exists" if select_value("SELECT COUNT(*) FROM sites").to_i > 1

    remove_index :users, %i[ site_id email ]
    add_index :users, :email, unique: true
    remove_index :templates, name: "index_templates_on_single_active_per_site"
    add_index :templates, :active, unique: true, where: "active", name: "index_templates_on_single_active"
    remove_index :templates, %i[ site_id name ]
    add_index :templates, :name, unique: true
    remove_index :nodes, %i[ site_id position ]
    add_index :nodes, :position, unique: true
    remove_index :nodes, %i[ site_id materialized_path ]
    add_index :nodes, :materialized_path, unique: true

    OWNED.each { |table| remove_reference table, :site, foreign_key: true, index: table == :media }

    remove_index :sites, :domain
    remove_column :sites, :domain
    execute "UPDATE sites SET id = 1"
    rename_index :sites, "index_sites_on_home_resource", "index_settings_on_home_resource"
    rename_table :sites, :settings
    add_check_constraint :settings, "id = 1", name: "settings_singleton"
  end
end
