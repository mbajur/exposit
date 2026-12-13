class CreateSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :settings do |t|
      t.string :title
      t.json :custom, null: false, default: {}
      t.references :home_resource, polymorphic: true

      t.timestamps

      t.check_constraint "id = 1", name: "settings_singleton"
    end
  end
end
