# From the custom has_secure_password auth to Devise. Both store bcrypt hashes (Devise
# without a pepper compares the same way), so existing passwords keep working. The custom
# auth's sessions table is replaced by Devise's cookie session (+ rememberable).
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
