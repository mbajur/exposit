module Exposit::Admin
  module Nodes
    class ContextMenusController < ApplicationController
      def show
        @node = Current.site.nodes.find(params.expect(:node_id))
        render layout: false
      end
    end
  end
end
