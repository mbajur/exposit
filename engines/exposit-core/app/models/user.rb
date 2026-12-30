# No sign-up; create users from the console: site.users.create!(email:, password:).
# Users belong to one site and can only sign in on its domain, with or without www.
class User < Exposit::Record
  devise :database_authenticatable, :rememberable

  belongs_to :site, default: -> { Current.site }

  # Devise's :validatable, but with emails unique per site.
  validates :email, presence: true, uniqueness: { scope: :site_id, case_sensitive: false },
    format: { with: Devise.email_regexp, allow_blank: true }, if: :will_save_change_to_email?
  validates :password, presence: true, confirmation: true, if: :password_required?
  validates :password, length: { in: Devise.password_length }, allow_blank: true

  class << self
    def find_first_by_auth_conditions(conditions, opts = {})
      super(conditions, opts.merge(site_id: Current.site&.id))
    end

    def serialize_from_session(...)
      on_current_site(super)
    end

    def serialize_from_cookie(...)
      on_current_site(super)
    end

    private
      def on_current_site(user)
        user if user && Current.site && user.site_id == Current.site.id
      end
  end

  private
    def password_required?
      !persisted? || !password.nil? || !password_confirmation.nil?
    end
end
