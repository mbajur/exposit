class CreateSections < ActiveRecord::Migration[8.1]
  def change
    create_table :sections do |t|
      t.string :title
      t.string :slug, null: false
      t.boolean :published
      t.integer :position, null: false

      t.timestamps
    end

    add_index :sections, :position, unique: true
    add_index :sections, :slug, unique: true
  end
end
