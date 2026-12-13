module Exposit
  module Front
    class Engine < ::Rails::Engine
      isolate_namespace Exposit::Front
    end
  end
end
