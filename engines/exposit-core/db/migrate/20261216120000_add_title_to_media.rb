# Media descriptions are Action Text (has_rich_text :description), so only the title is a column.
class AddTitleToMedia < ActiveRecord::Migration[8.1]
  def change
    add_column :media, :title, :string
  end
end
