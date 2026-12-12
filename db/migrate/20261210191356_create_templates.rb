class CreateTemplates < ActiveRecord::Migration[8.1]
  def change
    create_table :templates do |t|
      t.string :name, null: false
      t.text :layout, null: false, default: "" # Liquid template
      t.boolean :active, null: false, default: false

      t.timestamps
    end

    add_index :templates, :name, unique: true
    # At most one active template.
    add_index :templates, :active, unique: true, where: "active", name: "index_templates_on_single_active"
  end
end
