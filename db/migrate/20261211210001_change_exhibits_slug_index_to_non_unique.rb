class ChangeExhibitsSlugIndexToNonUnique < ActiveRecord::Migration[8.1]
  # Exhibit slugs are unique per section only; enforced in the database by the unique
  # section_items.materialized_path (section path + item slug).
  def change
    remove_index :exhibits, :slug, unique: true
    add_index :exhibits, :slug
  end
end
