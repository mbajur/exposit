class CreateSectionItems < ActiveRecord::Migration[8.1]
  def change
    create_table :section_items do |t|
      t.references :section, null: false, foreign_key: { to_table: :sections }, index: false # covered below
      t.references :item, polymorphic: true, null: false
      t.integer :position, null: false # managed by the positioning gem (1-based, no gaps, per section)

      t.timestamps
    end

    add_index :section_items, [ :section_id, :position ], unique: true
  end
end
