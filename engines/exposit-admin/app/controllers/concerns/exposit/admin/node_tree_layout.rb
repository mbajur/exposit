module Exposit::Admin::NodeTreeLayout
  extend ActiveSupport::Concern

  included do
    helper_method :nodes_by_parent
  end

  private
    def page_layout
      "exposit/admin/nodes"
    end

    def nodes_by_parent
      @nodes_by_parent ||= Node.order(:position).group_by(&:parent_id)
    end
end
