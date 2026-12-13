module Indexpo::Admin
  module Links
    class OptionsController < FormattedNodes::OptionsController
      self.node_class = Link
    end
  end
end
