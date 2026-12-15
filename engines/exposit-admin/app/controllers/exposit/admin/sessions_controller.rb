module Exposit::Admin
  class SessionsController < Devise::SessionsController
    # Devise prepends its own callbacks, which need the site; put it back in front.
    skip_before_action :set_current_site
    prepend_before_action :set_current_site

    rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_user_session_path, alert: "Try again later." }
  end
end
