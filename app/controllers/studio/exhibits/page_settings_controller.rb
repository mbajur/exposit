module Studio
  module Exhibits
    # Page settings of an exhibit (how it appears on the site), edited in the global modal:
    # /studio/exhibits/:exhibit_id/page_settings/edit. Saving just closes the modal (the edit
    # page doesn't show these, and refreshing would drop its unsaved changes); visited
    # directly it works as a regular page.
    class PageSettingsController < ApplicationController
      before_action :set_exhibit

      def edit
      end

      def update
        if @exhibit.update(page_settings_params)
          respond_to do |format|
            format.turbo_stream { render turbo_stream: turbo_stream.action(:close_modal, MODAL_FRAME_ID) }
            format.html { redirect_to edit_studio_exhibit_path(@exhibit), notice: "Page settings were saved.", status: :see_other }
          end
        else
          render :edit, status: :unprocessable_content
        end
      end

      private
        def set_exhibit
          @exhibit = Exhibit.find(params.expect(:exhibit_id))
        end

        def page_settings_params
          params.expect(exhibit: [ :home, :hide_from_index, :main ])
        end
    end
  end
end
