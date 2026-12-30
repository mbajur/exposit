# For controllers nested under a node with blocks: finds the node, on the current site only.
module Exposit::Admin::NodeBlocks
  extend ActiveSupport::Concern

  # exhibit_id: Exhibit, ... for every node type with blocks.
  NODE_TYPES = Node.types.select(&:has_blocks?).index_by { :"#{_1.model_name.singular_route_key}_id" }.freeze

  included do
    before_action :set_node
  end

  private
    def set_node
      key, model = NODE_TYPES.find { |key, _| params.key?(key) }
      @node = model.where(site: Current.site).find(params[key])
    end

    def blocks_path
      polymorphic_path([ @node, :blocks ])
    end
end
