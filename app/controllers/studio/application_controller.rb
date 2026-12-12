module Studio
  # Base for all Studio controllers (`ApplicationController` inside `module Studio`
  # resolves to this class), adding the Studio layout with its top menu.
  class ApplicationController < ::ApplicationController
    private
      def page_layout
        "studio"
      end
  end
end
