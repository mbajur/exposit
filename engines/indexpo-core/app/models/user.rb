# No sign-up; create users from the console.
class User < Indexpo::Record
  devise :database_authenticatable, :rememberable, :validatable
end
