class CreateExhibits < ActiveRecord::Migration[8.1]
  def change
    create_table :exhibits do |t|
      t.string :title
      t.string :slug, null: false
      t.boolean :published
      t.boolean :hide_from_index
      t.boolean :main
      t.string :password
      t.string :format_key
      t.json :format_options, null: false, default: {}

      t.timestamps
    end

    add_index :exhibits, :slug, unique: true
  end
end
