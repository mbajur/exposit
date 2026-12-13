class AddPrivateSiteToSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :settings, :private_site, :boolean, null: false, default: false
  end
end
