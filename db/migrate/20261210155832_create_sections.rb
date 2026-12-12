class CreateSections < ActiveRecord::Migration[8.1]
  def change
    create_table :sections do |t|
      t.string :title
      t.string :slug, null: false # friendly_id
      t.boolean :published
      t.integer :position, null: false # managed by the positioning gem (1-based, no gaps)

      t.timestamps
    end

    add_index :sections, :position, unique: true
    add_index :sections, :slug, unique: true
  end
end
