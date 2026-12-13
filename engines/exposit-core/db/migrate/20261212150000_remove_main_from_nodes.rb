class RemoveMainFromNodes < ActiveRecord::Migration[8.1]
  def change
    remove_column :nodes, :main, :boolean
  end
end
