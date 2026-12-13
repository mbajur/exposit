module Exposit::Admin
  module Settings
    class ApplicationController < Exposit::Admin::ApplicationController
      private
        def page_layout
          "exposit/admin/settings"
        end
    end
  end
end
