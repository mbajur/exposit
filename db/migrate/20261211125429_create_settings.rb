class CreateSettings < ActiveRecord::Migration[8.1]
  def change
    # Site-wide settings: a single row (see Setting.instance).
    create_table :settings do |t|
      t.string :title
      t.json :custom, null: false, default: {} # template-registered settings: name => value
      t.references :home_resource, polymorphic: true # the site's home page: a Section or Exhibit

      t.timestamps

      t.check_constraint "id = 1", name: "settings_singleton"
    end
  end
end
