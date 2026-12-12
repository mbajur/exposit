module Studio
  module Settings
    # Base for Studio settings pages: the Studio layout plus the settings sub nav
    # (layouts/studio/settings).
    class ApplicationController < Studio::ApplicationController
      private
        def page_layout
          "studio/settings"
        end
    end
  end
end
