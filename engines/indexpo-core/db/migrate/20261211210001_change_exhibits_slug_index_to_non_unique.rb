class ChangeExhibitsSlugIndexToNonUnique < ActiveRecord::Migration[8.1]
  def change
    remove_index :exhibits, :slug, unique: true
    add_index :exhibits, :slug
  end
end
