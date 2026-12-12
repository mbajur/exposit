class ApplicationController < ActionController::Base
  # Every controller requires a signed-in user (Devise) unless it skips this (the public
  # site, Devise's own controllers).
  before_action :authenticate_user!, unless: :devise_controller?

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  MODAL_FRAME_ID = "modal".freeze

  layout :resolve_layout
  helper_method :modal_request?

  private
    # Back to the page that required signing in, or the Studio.
    def after_sign_in_path_for(user)
      stored_location_for(user) || studio_sections_path
    end

    def after_sign_out_path_for(_scope)
      new_user_session_path
    end

    # Requests made from the global <turbo-frame id="modal"> get the slim modal layout,
    # so any page can be opened in the modal (link with data-turbo-frame="modal")
    # while still working as a regular full page when visited directly.
    def modal_request?
      turbo_frame_request_id == MODAL_FRAME_ID
    end

    def resolve_layout
      if modal_request?
        "modal"
      elsif turbo_frame_request?
        "turbo_rails/frame"
      else
        page_layout
      end
    end

    # Layout for regular full-page requests; namespaces override it (e.g. Studio).
    def page_layout
      "application"
    end
end
