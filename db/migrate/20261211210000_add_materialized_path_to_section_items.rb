class AddMaterializedPathToSectionItems < ActiveRecord::Migration[8.1]
  # Minimal models so the backfill doesn't depend on the app's (changing) models.
  class Section < ActiveRecord::Base
    self.table_name = "sections"
  end

  class SectionItem < ActiveRecord::Base
    self.table_name = "section_items"
  end

  def up
    add_column :section_items, :materialized_path, :string

    sections = Section.all.index_by(&:id)
    slug_path = ->(section) { [ *(slug_path.(sections[section.parent_id]) if section.parent_id), section.slug ] }

    SectionItem.find_each do |section_item|
      item_slug = select_value("SELECT slug FROM #{section_item.item_type.tableize} WHERE id = #{section_item.item_id.to_i}")
      section_item.update_columns(materialized_path: "/" + [ *slug_path.(sections.fetch(section_item.section_id)), item_slug ].join("/"))
    end

    change_column_null :section_items, :materialized_path, false
    add_index :section_items, :materialized_path, unique: true
  end

  def down
    remove_column :section_items, :materialized_path
  end
end
