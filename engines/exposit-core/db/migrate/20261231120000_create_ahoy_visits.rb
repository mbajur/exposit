# Visits as Ahoy records them, less everything that could tell who the visitor was, and the monthly
# totals that stay once they are deleted.
class CreateAhoyVisits < ActiveRecord::Migration[8.1]
  def change
    create_table :ahoy_visits do |t|
      t.references :site, null: false, foreign_key: true, index: false
      t.date :visited_on, null: false
      t.string :visitor_token, null: false
      t.string :path, null: false
      t.string :referrer
      t.string :country, limit: 2
      t.index %i[ site_id visited_on ]
    end

    create_table :monthly_visit_totals do |t|
      t.references :site, null: false, foreign_key: true, index: false
      t.date :month, null: false
      t.date :first_visited_on, null: false
      t.integer :visits, null: false, default: 0
      t.integer :uniques, null: false, default: 0
      t.integer :referrals, null: false, default: 0
      t.index %i[ site_id month ], unique: true
    end
  end
end
