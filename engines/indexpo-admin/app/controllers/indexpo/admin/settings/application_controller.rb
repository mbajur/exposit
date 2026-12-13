module Indexpo::Admin
  module Settings
    class ApplicationController < Indexpo::Admin::ApplicationController
      private
        def page_layout
          "indexpo/admin/settings"
        end
    end
  end
end
