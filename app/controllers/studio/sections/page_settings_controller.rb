module Studio
  module Sections
    # Page settings of a section, like Studio::Exhibits::PageSettingsController: edited in the
    # global modal (/studio/sections/:section_id/page_settings/edit); saving closes it.
    class PageSettingsController < ApplicationController
      before_action :set_section

      def edit
      end

      def update
        if @section.update(page_settings_params)
          respond_to do |format|
            format.turbo_stream { render turbo_stream: turbo_stream.action(:close_modal, MODAL_FRAME_ID) }
            format.html { redirect_to edit_studio_section_path(@section), notice: "Page settings were saved.", status: :see_other }
          end
        else
          render :edit, status: :unprocessable_content
        end
      end

      private
        def set_section
          @section = Section.find(params.expect(:section_id))
        end

        def page_settings_params
          params.expect(section: [ :home, :hide_from_index, :main ])
        end
    end
  end
end
