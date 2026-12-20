module Exposit::Admin
  class FilesController < FormattedNodesController
    self.node_class = FileNode

    private
      def permitted_attributes
        super + [ :file ]
      end
  end
end
