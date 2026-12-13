module Indexpo
  module Core
    # Not isolated: models stay top-level so STI/polymorphic type columns keep their values.
    class Engine < ::Rails::Engine
      engine_name "indexpo_core"

      ActiveSupport::Inflector.inflections(:en) do |inflect|
        inflect.uncountable "media"
      end

      initializer "indexpo_core.migrations" do |app|
        unless app.root.to_s.start_with?(root.to_s)
          paths["db/migrate"].expanded.each do |path|
            app.config.paths["db/migrate"] << path
          end
        end
      end
    end
  end
end
