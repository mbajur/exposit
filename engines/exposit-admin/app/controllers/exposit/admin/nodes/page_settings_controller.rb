module Exposit::Admin
  module Nodes
    class PageSettingsController < ApplicationController
      include NodeTreeLayout

      before_action :set_node

      def edit
      end

      def update
        if @node.update(params.expect(node: [ :home, :hide_from_index ]))
          redirect_to edit_node_page_settings_path(@node), notice: "Page settings were saved.", status: :see_other
        else
          render :edit, status: :unprocessable_content
        end
      end

      private
        def set_node
          @node = Current.site.nodes.find(params.expect(:node_id))
        end
    end
  end
end
