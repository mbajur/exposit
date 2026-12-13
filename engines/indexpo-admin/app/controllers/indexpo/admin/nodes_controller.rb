module Indexpo::Admin
  class NodesController < ApplicationController
    before_action :set_node, only: %i[ move destroy ]

    def index
      @nodes_by_parent = Node.order(:position).group_by(&:parent_id)
    end

    def new
      @node = Node.new(parent_id: params[:parent_id], type: Node::TYPES.first)
    end

    def create
      attributes = params.expect(node: [ :title, :type, :parent_id ])
      @node = (Node.type_class(attributes[:type]) || Node).new(attributes.except(:type))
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
        @node = Node.find(params.expect(:id))
      end
  end
end
