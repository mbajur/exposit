# A site's domain is now stored without "www.", which is a setting instead. Sites stored with it get the
# setting switched on, so their address stays the same.
#
# Where both x and www.x exist as sites, both are left alone: each still answers on its own host only.
class AddRedirectToWwwToSites < ActiveRecord::Migration[8.1]
  def up
    add_column :sites, :redirect_to_www, :boolean, default: false, null: false

    execute <<~SQL
      UPDATE sites SET domain = SUBSTR(domain, 5), redirect_to_www = TRUE
      WHERE domain LIKE 'www.%.%'
        AND NOT EXISTS (SELECT 1 FROM sites AS others WHERE others.domain = SUBSTR(sites.domain, 5))
    SQL

    select_values("SELECT domain FROM sites WHERE domain LIKE 'www.%.%' ORDER BY id").each do |domain|
      say "#{domain} is kept as it is: #{domain.delete_prefix("www.")} is another site"
    end
  end

  def down
    execute "UPDATE sites SET domain = 'www.' || domain WHERE redirect_to_www"
    remove_column :sites, :redirect_to_www
  end
end
