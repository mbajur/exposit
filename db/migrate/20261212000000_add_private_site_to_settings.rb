class AddPrivateSiteToSettings < ActiveRecord::Migration[8.1]
  def change
    # When true, the public site is only available to signed-in users (others get a 503).
    add_column :settings, :private_site, :boolean, null: false, default: false
  end
end
