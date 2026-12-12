module Studio
  module Settings
    # General site settings (built-in columns of the Setting row, e.g. the site title and
    # whether the site is private).
    class GeneralController < ApplicationController
      before_action :set_setting

      def show
      end

      def update
        if @setting.update(setting_params)
          redirect_to studio_settings_general_path, notice: "Settings were saved.", status: :see_other
        else
          render :show, status: :unprocessable_content
        end
      end

      private
        def set_setting
          @setting = Setting.instance
        end

        def setting_params
          params.expect(setting: [ :title, :private_site ])
        end
    end
  end
end
