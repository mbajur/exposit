class AddHomeResourceToSettings < ActiveRecord::Migration[8.1]
  def change
    add_reference :settings, :home_resource, polymorphic: true, null: true
  end
end
