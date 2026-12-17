# Text blocks: just a rich text body (action_text_rich_texts, name "body").
class CreateTexts < ActiveRecord::Migration[8.1]
  def change
    create_table :texts do |t|
      t.references :site, null: false, foreign_key: true
      t.timestamps
    end
  end
end
