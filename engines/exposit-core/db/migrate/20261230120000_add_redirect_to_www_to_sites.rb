# A site's domain is now stored without "www.", which is a setting instead. Sites stored with it get the
# setting switched on, so their address stays the same.
class AddRedirectToWwwToSites < ActiveRecord::Migration[8.1]
  def up
    add_column :sites, :redirect_to_www, :boolean, default: false, null: false

    execute <<~SQL
      UPDATE sites SET domain = SUBSTR(domain, 5), redirect_to_www = TRUE
      WHERE domain LIKE 'www.%.%'
    SQL
  end

  def down
    execute "UPDATE sites SET domain = 'www.' || domain WHERE redirect_to_www"
    remove_column :sites, :redirect_to_www
  end
end
