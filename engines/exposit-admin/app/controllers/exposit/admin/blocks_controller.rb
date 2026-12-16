module Exposit::Admin
  class BlocksController < ApplicationController
    include NodeTreeLayout

    NODE_TYPES = { exhibit_id: Exhibit, link_id: Link }.freeze

    # What each blockable type's form (blocks/forms/_<blockable_name>) may change.
    PERMITTED_ATTRIBUTES = { "Media" => %i[ title description file ] }.freeze

    helper_method :block_errors

    before_action :set_node
    before_action :set_block, only: %i[ edit update move destroy ]

    def index
    end

    # One file per request, as media[file]: an upload or a direct-uploaded blob's signed id.
    # media_upload_controller.js sends upload_id, the queue row the turbo stream answers to.
    def create
      @block = @node.blocks.new(blockable: Current.site.media.new(params.expect(media: [ :file ])))
      @upload_id = params[:upload_id].presence if params[:upload_id].to_s.match?(/\Aupload_[\w-]+\z/)
      saved = @block.save

      respond_to do |format|
        format.turbo_stream { render :create, status: saved ? :created : :unprocessable_content }
        format.html do
          if saved
            redirect_to blocks_path, notice: "Media was successfully added.", status: :see_other
          else
            redirect_to blocks_path, alert: block_errors(@block), status: :see_other
          end
        end
      end
    end

    def edit
    end

    def update
      if @block.blockable.update(blockable_params)
        redirect_to blocks_path, notice: "#{@block.blockable_type} was successfully updated.", status: :see_other
      else
        discard_rejected_file
        render :edit, status: :unprocessable_content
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

      def blockable_params
        params.expect(@block.blockable_name => PERMITTED_ATTRIBUTES.fetch(@block.blockable_type))
      end

      # A rejected replacement upload was never stored, so the form previews the current file instead.
      def discard_rejected_file
        blockable = @block.blockable
        if blockable.respond_to?(:file) && blockable.attachment_changes.delete("file")
          blockable.association(:file_attachment).reload
        end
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
