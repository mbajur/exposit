module Exposit::Admin
  module Nodes
    class ContextMenusController < ApplicationController
      def show
        @node = Current.site.nodes.find(params.expect(:node_id))
        @siblings = Current.site.nodes.where(parent_id: @node.parent_id).order(:position).ids
        render layout: false
      end
    end
  end
end
