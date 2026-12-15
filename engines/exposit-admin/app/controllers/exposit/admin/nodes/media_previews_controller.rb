module Exposit::Admin
  module Nodes
    class MediaPreviewsController < ApplicationController
      LIMIT = 12

      def show
        @node = Current.site.nodes.find(params.expect(:node_id))
        raise ActiveRecord::RecordNotFound, "#{@node.model_name.human} has no blocks" unless @node.respond_to?(:blocks)

        @blocks = Block.preload_contents(@node.blocks.limit(LIMIT))
      end
    end
  end
end
