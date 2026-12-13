module Indexpo
  module Admin
    class Engine < ::Rails::Engine
      isolate_namespace Indexpo::Admin

      initializer "indexpo_admin.assets" do |app|
        app.config.assets.paths << root.join("app/javascript") << root.join("vendor/javascript")
      end

      initializer "indexpo_admin.importmap", before: "importmap" do |app|
        app.config.importmap.paths << root.join("config/importmap.rb")
        app.config.importmap.cache_sweepers << root.join("app/javascript")
      end

      # Devise is only used for the admin.
      initializer "indexpo_admin.devise" do
        Devise.parent_controller = "Indexpo::Admin::ApplicationController"
        Devise.router_name = :indexpo_admin
      end
    end
  end
end
