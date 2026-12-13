class CreateSectionItems < ActiveRecord::Migration[8.1]
  def change
    create_table :section_items do |t|
      t.references :section, null: false, foreign_key: { to_table: :sections }, index: false
      t.references :item, polymorphic: true, null: false
      t.integer :position, null: false

      t.timestamps
    end

    add_index :section_items, [ :section_id, :position ], unique: true
  end
end
