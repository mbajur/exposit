module Exposit
  module Admin
    class Engine < ::Rails::Engine
      isolate_namespace Exposit::Admin

      initializer "exposit_admin.assets" do |app|
        app.config.assets.paths << root.join("app/javascript") << root.join("vendor/javascript")
      end

      initializer "exposit_admin.importmap", before: "importmap" do |app|
        app.config.importmap.paths << root.join("config/importmap.rb")
        app.config.importmap.cache_sweepers << root.join("app/javascript")
      end

      # Devise is only used for the admin.
      initializer "exposit_admin.devise" do
        Devise.parent_controller = "Exposit::Admin::ApplicationController"
        Devise.router_name = :exposit_admin
      end
    end
  end
end
