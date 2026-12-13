class AddNestedSetToSections < ActiveRecord::Migration[8.1]
  def change
    add_column :sections, :parent_id, :integer, null: true
    add_column :sections, :lft, :integer, null: false
    add_column :sections, :rgt, :integer, null: false

    add_index :sections, :parent_id
    add_index :sections, :lft
    add_index :sections, :rgt
  end
end
