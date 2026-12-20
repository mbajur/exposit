module Exposit::Admin
  class BlocksController < ApplicationController
    include NodeTreeLayout

    # exhibit_id: Exhibit, ... for every node type with blocks.
    NODE_TYPES = Node.types.select(&:has_blocks?).index_by { :"#{_1.model_name.singular_route_key}_id" }.freeze

    # What each blockable type's form (blocks/forms/_<blockable_name>) may set.
    PERMITTED_ATTRIBUTES = { "Media" => %i[ title description file ], "Text" => %i[ body ] }.freeze

    helper_method :block_errors

    before_action :set_node
    before_action :set_block, only: %i[ edit update move destroy ]

    def index
    end

    # ?type=Text
    def new
      @block = @node.blocks.new(blockable: blockable_class(params[:type]).new)
    end

    # The type comes from the params' scope: media[…] or text[…].
    # Media arrives one file per request, as media[file]: an upload or a direct-uploaded blob's signed id;
    # media_upload_controller.js also sends upload_id, the queue row its turbo stream answers to.
    def create
      klass = blockable_class(Block::TYPES.find { params.key?(it.constantize.model_name.param_key) })
      @block = @node.blocks.new(blockable: klass.new(blockable_params(klass)))
      @upload_id = params[:upload_id].presence if params[:upload_id].to_s.match?(/\Aupload_[\w-]+\z/)
      saved = @block.save

      # Turbo also asks for streams when it submits the Text form, so only media uploads get one.
      if @block.media? && request.format.turbo_stream?
        render :create, formats: :turbo_stream, status: saved ? :created : :unprocessable_content
      elsif saved
        redirect_to blocks_path, notice: "#{klass.model_name.human} was successfully added.", status: :see_other
      elsif @block.media?
        # A plain upload form has nothing to re-render.
        redirect_to blocks_path, alert: block_errors(@block), status: :see_other
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @block.blockable.update(blockable_params(@block.blockable_class))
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

      def blockable_class(type)
        type.presence_in(Block::TYPES)&.constantize or raise ActionController::BadRequest, "Unknown block type"
      end

      def blockable_params(klass)
        params.expect(klass.model_name.param_key => PERMITTED_ATTRIBUTES.fetch(klass.name))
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
