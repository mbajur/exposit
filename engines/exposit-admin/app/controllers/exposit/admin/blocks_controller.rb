module Exposit::Admin
  class BlocksController < ApplicationController
    include NodeTreeLayout

    NODE_TYPES = { exhibit_id: Exhibit, link_id: Link }.freeze

    before_action :set_node
    before_action :set_block, only: %i[ move destroy ]

    def index
    end

    # Uploads arrive as media[file]; each becomes a Media inside a new block.
    def create
      block = @node.blocks.new(blockable: Current.site.media.new(params.expect(media: [ :file ])))

      if block.save
        redirect_to blocks_path, notice: "Media was successfully added.", status: :see_other
      else
        redirect_to blocks_path, alert: block_errors(block), status: :see_other
      end
    end

    def move
      @block.update!(position: params.expect(:position))
      head :no_content
    rescue Positioning::Error => e
      render plain: e.message, status: :unprocessable_content
    end

    def destroy
      @block.destroy!
      redirect_to blocks_path, notice: "#{@block.blockable_type} was successfully removed.", status: :see_other
    end

    private
      def set_node
        key, model = NODE_TYPES.find { |key, _| params.key?(key) }
        @node = model.where(site: Current.site).find(params[key])
      end

      def set_block
        @block = @node.blocks.find(params.expect(:id))
      end

      def blocks_path
        polymorphic_path([ @node, :blocks ])
      end

      # The blockable's own errors ("File type must be…") rather than "Blockable is invalid".
      def block_errors(block)
        messages = block.blockable&.errors&.full_messages.presence || block.errors.full_messages
        messages.to_sentence
      end
  end
end
