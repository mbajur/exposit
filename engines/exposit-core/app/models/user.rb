# No sign-up; create users from the console.
class User < Exposit::Record
  devise :database_authenticatable, :rememberable, :validatable
end
