module Exposit::Admin
  module Nodes
    class ContextMenusController < ApplicationController
      def show
        @node = Node.find(params.expect(:node_id))
        render layout: false
      end
    end
  end
end
