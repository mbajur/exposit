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
        params.expect(node_class.model_name.param_key => permitted_attributes)
      end

      def permitted_attributes
        [ :title, :parent_id, :description, :published, *(:mount if node_class.homepageable?), *(:format_key if node_class.has_format?), *node_class.custom_data_attributes ]
      end
  end
end
