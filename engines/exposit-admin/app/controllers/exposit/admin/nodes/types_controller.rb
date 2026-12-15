module Exposit::Admin
  module Nodes
    class TypesController < ApplicationController
      include NodeTreeLayout

      def index
        @parent = Current.site.nodes.find(params[:node_id]) if params[:node_id]
        if @parent && !@parent.can_have_children?
          redirect_to edit_polymorphic_path(@parent), alert: "#{@parent.title} can't have children."
        end
      end
    end
  end
end
