module Exposit::Admin
  module Nodes
    class MediaPreviewsController < ApplicationController
      LIMIT = 12

      def show
        @node = Current.site.nodes.find(params.expect(:node_id))
        raise ActiveRecord::RecordNotFound, "#{@node.model_name.human} has no media" unless @node.respond_to?(:item_media)

        @item_media = @node.item_media.includes(media: { file_attachment: :blob }).limit(LIMIT)
      end
    end
  end
end
