module Exposit::Admin
  class ApplicationController < ActionController::Base
    before_action :authenticate_user!, unless: :devise_controller?

    # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
    allow_browser versions: :modern

    # Changes to the importmap will invalidate the etag for HTML responses
    stale_when_importmap_changes

    MODAL_FRAME_ID = "modal".freeze
    PANEL_FRAME_ID = "node_panel".freeze

    layout :resolve_layout
    helper_method :modal_request?

    private
      def after_sign_in_path_for(user)
        stored_location_for(user) || nodes_path
      end

      def after_sign_out_path_for(_scope)
        new_user_session_path
      end

      # Any page can be opened in the modal and still works as a full page.
      def modal_request?
        turbo_frame_request_id == MODAL_FRAME_ID
      end

      def resolve_layout
        if modal_request?
          "exposit/admin/modal"
        elsif turbo_frame_request_id == PANEL_FRAME_ID
          "exposit/admin/node_panel"
        elsif turbo_frame_request?
          "turbo_rails/frame"
        else
          page_layout
        end
      end

      def page_layout
        devise_controller? ? "exposit/admin/base" : "exposit/admin/application"
      end
  end
end
