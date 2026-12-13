module Indexpo::Admin
  module Exhibits
    class OptionsController < FormattedNodes::OptionsController
      self.node_class = Exhibit
    end
  end
end
