module Exposit
  module Core
    # Not isolated: models stay top-level so STI/polymorphic type columns keep their values.
    class Engine < ::Rails::Engine
      engine_name "exposit_core"

      ActiveSupport::Inflector.inflections(:en) do |inflect|
        inflect.uncountable "media"
      end

      initializer "exposit_core.migrations" do |app|
        unless app.root.to_s.start_with?(root.to_s)
          paths["db/migrate"].expanded.each do |path|
            app.config.paths["db/migrate"] << path
          end
        end
      end

      initializer "exposit_core.cloudflare" do |app|
        Cloudflare.downloaded_list = app.root.join("storage/cloudflare-ranges.txt")
        app.config.middleware.insert_before ActionDispatch::RemoteIp, Cloudflare::VisitorAddress
      end

      # Active Storage has loaded its processor by now, unless libvips isn't installed.
      config.after_initialize do
        ::ImageProcessing::Vips::Processor.include(FrameResizing) if defined?(::ImageProcessing::Vips::Processor)
      end
    end
  end
end
