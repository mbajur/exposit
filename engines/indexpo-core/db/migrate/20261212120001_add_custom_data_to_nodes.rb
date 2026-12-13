class AddCustomDataToNodes < ActiveRecord::Migration[8.1]
  def change
    add_column :nodes, :custom_data, :json, default: {}, null: false
  end
end
