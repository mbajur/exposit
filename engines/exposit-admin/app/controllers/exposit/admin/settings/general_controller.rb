module Exposit::Admin
  module Settings
    class GeneralController < ApplicationController
      before_action :set_site

      def show
      end

      def update
        if @site.update(site_params)
          redirect_to settings_general_path, notice: "Settings were saved.", status: :see_other
        else
          render :show, status: :unprocessable_content
        end
      end

      private
        def set_site
          @site = Current.site
        end

        def site_params
          params.expect(site: [ :title, :domain, :redirect_to_www, :private_site, :favicon ])
        end
    end
  end
end
