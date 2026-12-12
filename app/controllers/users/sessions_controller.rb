module Users
  # Devise sign in/out of the Studio, rate limited like before (no sign-up or password reset).
  class SessionsController < Devise::SessionsController
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_user_session_path, alert: "Try again later." }
  end
end
