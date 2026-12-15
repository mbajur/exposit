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
          redirect_to edit_polymorphic_path([ @node, :options ]), notice: "Format settings were saved.", status: :see_other
        else
          @errors += @node.errors.full_messages
          @values = @format.option_values(@node.format_options.merge(values))
          render :edit, status: :unprocessable_content
        end
      end

      private
        def set_node
          @node = node_class.where(site: Current.site).find(params.expect(:"#{node_class.model_name.param_key}_id"))
        end

        def set_format
          @template = Current.site.templates.active
          @format_key = @node.format_key
          @format = @template&.format_for(@format_key)
        end
    end
  end
end
