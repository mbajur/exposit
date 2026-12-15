module Exposit::Admin
  class FormattedNodesController < ApplicationController
    include NodeTreeLayout

    class_attribute :node_class

    before_action :set_node

    def edit
    end

    def update
      if @node.update(node_params)
        redirect_to edit_polymorphic_path(@node), notice: "#{@node.model_name.human} was successfully updated.", status: :see_other
      else
        render :edit, status: :unprocessable_content
      end
    end

    private
      def set_node
        @node = node_class.where(site: Current.site).find(params.expect(:id))
      end

      def node_params
        params.expect(node_class.model_name.param_key => [ :title, :parent_id, :description, :format_key, :published, *node_class.custom_data_attributes ])
      end
  end
end
