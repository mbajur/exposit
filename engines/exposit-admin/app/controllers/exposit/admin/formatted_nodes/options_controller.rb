module Exposit::Admin
  module FormattedNodes
    class OptionsController < ApplicationController
      include NodeTreeLayout

      class_attribute :node_class

      before_action :set_node, :set_format

      def edit
        @values = @format&.option_values(@node.format_options) || {}
      end

      def update
        return head :unprocessable_content unless @format

        definitions = @format.option_definitions.index_by(&:name)
        submitted = params.fetch(:options, {}).permit(*definitions.keys).to_h
        invalid, valid = submitted.partition { |name, value| !definitions[name].valid?(value) }
        @errors = invalid.map { |name, _| definitions[name].invalid_message }
        values = valid.to_h { |name, value| [ name, definitions[name].cast(value) ] }

        if @errors.empty? && @node.update(format_options: @node.format_options.merge(values))
          respond_to do |format|
            format.turbo_stream { render turbo_stream: turbo_stream.action(:close_modal, MODAL_FRAME_ID) }
            format.html { redirect_to edit_polymorphic_path(@node), notice: "Format options were saved.", status: :see_other }
          end
        else
          @errors += @node.errors.full_messages
          @values = @format.option_values(@node.format_options.merge(values))
          render :edit, status: :unprocessable_content
        end
      end

      private
        def set_node
          @node = node_class.find(params.expect(:"#{node_class.model_name.param_key}_id"))
        end

        # format_key comes from the edit form, so the modal follows an unsaved format change.
        def set_format
          @template = ::Template.active
          @format_key = params.key?(:format_key) ? params[:format_key].presence : @node.format_key
          @format = @template&.format_for(@format_key)
        end
    end
  end
end
