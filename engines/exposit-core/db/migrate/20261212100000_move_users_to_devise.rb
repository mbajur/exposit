# Devise compares the same bcrypt hashes, so existing passwords keep working.
class MoveUsersToDevise < ActiveRecord::Migration[8.1]
  def change
    rename_column :users, :email_address, :email
    rename_column :users, :password_digest, :encrypted_password
    add_column :users, :remember_created_at, :datetime

    drop_table :sessions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :ip_address
      t.string :user_agent, limit: 4096

      t.timestamps
    end
  end
end
