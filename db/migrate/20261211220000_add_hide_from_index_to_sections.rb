class AddHideFromIndexToSections < ActiveRecord::Migration[8.1]
  def change
    add_column :sections, :hide_from_index, :boolean # page settings, like exhibits
  end
end
