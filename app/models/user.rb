# Studio user, authenticated with Devise (email + password). There's no sign-up or password
# reset, so users are created from the console:
#
#   User.create!(email: "me@example.com", password: "…")
class User < ApplicationRecord
  devise :database_authenticatable, :rememberable, :validatable
end
