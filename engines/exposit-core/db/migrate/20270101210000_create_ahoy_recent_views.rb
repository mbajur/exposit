# The page views counted lately, so that refreshing a page doesn't count it again.
class CreateAhoyRecentViews < ActiveRecord::Migration[8.1]
  def change
    create_table :ahoy_recent_views, id: false do |t|
      t.string :digest, null: false, primary_key: true
      t.datetime :counted_at, null: false
    end
  end
end
