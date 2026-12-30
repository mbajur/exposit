module Exposit::Admin
  # Several of a node's blocks at once, as ?ids=1,2,3: the menu of what can be done with them, and removing them.
  class BlockSelectionsController < ApplicationController
    include NodeBlocks

    def show
      @block_ids = selected_blocks.ids
      render layout: false
    end

    def destroy
      removed = Block.transaction { selected_blocks.each(&:destroy!) }

      if removed.any?
        redirect_to blocks_path, notice: "#{helpers.pluralize(removed.size, "block")} successfully removed.", status: :see_other
      else
        redirect_to blocks_path, alert: "No blocks were removed.", status: :see_other
      end
    end

    private
      # Only the node's own; ids of other or already removed blocks are left out.
      def selected_blocks
        @node.blocks.where(id: params[:ids].to_s.split(",").grep(/\A\d+\z/))
      end
  end
end
