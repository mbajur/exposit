module Exposit::Admin
  class NodesController < ApplicationController
    include NodeTreeLayout

    before_action :set_node, only: %i[ move destroy ]

    def index
    end

    def new
      type = Node::TYPES.include?(params[:type]) ? params[:type] : Node::TYPES.first
      @node = Current.site.nodes.new(parent_id: params[:parent_id], type: type)
    end

    def create
      attributes = params.expect(node: [ :title, :type, :parent_id ])
      @node = (Node.type_class(attributes[:type]) || Node).new(attributes.except(:type).merge(site: Current.site))
      @node.type = attributes[:type]

      if @node.save
        redirect_to edit_polymorphic_path(@node), notice: "#{@node.model_name.human} was successfully created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def move
      @node.update!(position: params.expect(:position))
      head :no_content
    rescue Positioning::Error => e
      render plain: e.message, status: :unprocessable_content
    end

    def destroy
      if @node.destroy
        redirect_to nodes_path, notice: "#{@node.title} was destroyed.", status: :see_other
      else
        redirect_to edit_polymorphic_path(@node), alert: "#{@node.title} has children. Move or destroy them first.", status: :see_other
      end
    end

    private
      def set_node
        @node = Current.site.nodes.find(params.expect(:id))
      end
  end
end
