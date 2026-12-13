# Sections become Exhibit nodes with their exhibits as children, keeping public paths.
class ReplaceSectionsWithNodes < ActiveRecord::Migration[8.1]
  class Section < ActiveRecord::Base
    self.table_name = "sections"
  end

  class SectionItem < ActiveRecord::Base
    self.table_name = "section_items"
  end

  class Exhibit < ActiveRecord::Base
    self.table_name = "exhibits"
  end

  class Node < ActiveRecord::Base
    self.table_name = "nodes"
    self.inheritance_column = nil
  end

  def up
    create_table :nodes do |t|
      t.string :type, null: false
      t.string :title
      t.string :slug, null: false
      t.string :materialized_path, null: false

      t.integer :parent_id
      t.integer :lft, null: false
      t.integer :rgt, null: false
      t.integer :position, null: false

      t.boolean :published
      t.boolean :hide_from_index
      t.boolean :main

      t.string :password
      t.string :format_key
      t.json :format_options, null: false, default: {}

      t.timestamps
    end
    add_index :nodes, :type
    add_index :nodes, :parent_id
    add_index :nodes, :lft
    add_index :nodes, :rgt
    add_index :nodes, :position, unique: true
    add_index :nodes, :materialized_path, unique: true

    convert_sections_and_exhibits

    drop_table :section_items
    drop_table :exhibits
    drop_table :sections
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private
    def convert_sections_and_exhibits
      @counter = 0
      @position = 0
      @node_ids = { "Section" => {}, "Exhibit" => {} }

      sections_by_parent = Section.order(:position).group_by(&:parent_id)
      items_by_section = SectionItem.where(item_type: "Exhibit").order(:position).group_by(&:section_id)
      exhibits = Exhibit.all.index_by(&:id)

      emit_section = ->(section, parent) do
        emit(section, parent) do |node|
          items_by_section.fetch(section.id, []).each { |item| emit(exhibits.delete(item.item_id), node) if exhibits.key?(item.item_id) }
          sections_by_parent.fetch(section.id, []).each { |child| emit_section.(child, node) }
        end
      end
      sections_by_parent.fetch(nil, []).each { |section| emit_section.(section, nil) }
      exhibits.values.sort_by(&:id).each { |exhibit| emit(exhibit, nil) }

      repoint "item_media", "item"
      repoint "action_text_rich_texts", "record"
      repoint "active_storage_attachments", "record"
      repoint "settings", "home_resource"
    end

    def emit(record, parent)
      kind = record.class.name.demodulize
      siblings = Node.where(parent_id: parent&.id).pluck(:slug)
      slug = record.slug
      slug = "#{record.slug}-#{(2..).find { |n| siblings.exclude?("#{record.slug}-#{n}") }}" if siblings.include?(slug)

      node = Node.create!(
        type: "Exhibit", title: record.title, slug: slug,
        materialized_path: "#{parent&.materialized_path}/#{slug}",
        parent_id: parent&.id, lft: @counter += 1, rgt: 0, position: @position += 1,
        published: record.published, hide_from_index: record.hide_from_index, main: record.main,
        password: (record.password if kind == "Exhibit"),
        format_key: (record.format_key if kind == "Exhibit"),
        format_options: (kind == "Exhibit" ? record.format_options : {}) || {},
        created_at: record.created_at, updated_at: record.updated_at
      )
      @node_ids[kind][record.id] = node.id
      yield node if block_given?
      node.update_columns(rgt: @counter += 1)
    end

    # Polymorphic columns store the STI base class, "Node".
    def repoint(table, prefix)
      @node_ids.each do |type, ids|
        ids.each do |old_id, new_id|
          execute <<~SQL
            UPDATE #{table} SET #{prefix}_type = 'Node', #{prefix}_id = #{new_id.to_i}
            WHERE #{prefix}_type = #{connection.quote(type)} AND #{prefix}_id = #{old_id.to_i}
          SQL
        end
      end
    end
end
