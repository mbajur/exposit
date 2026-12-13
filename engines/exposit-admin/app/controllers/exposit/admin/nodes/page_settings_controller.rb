module Exposit::Admin
  module Nodes
    class PageSettingsController < ApplicationController
      include NodeTreeLayout

      before_action :set_node

      def edit
      end

      def update
        if @node.update(params.expect(node: [ :home, :hide_from_index ]))
          respond_to do |format|
            # Just close the modal; refreshing the edit page would drop its unsaved changes.
            format.turbo_stream { render turbo_stream: turbo_stream.action(:close_modal, MODAL_FRAME_ID) }
            format.html { redirect_to edit_polymorphic_path(@node), notice: "Page settings were saved.", status: :see_other }
          end
        else
          render :edit, status: :unprocessable_content
        end
      end

      private
        def set_node
          @node = Node.find(params.expect(:node_id))
        end
    end
  end
end
