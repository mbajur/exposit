Exposit::Admin::Engine.routes.draw do
  devise_for :users, class_name: "User", module: :devise, only: :sessions,
    controllers: { sessions: "exposit/admin/sessions" }

  root to: redirect("nodes")

  concern :media_attachable do
    resources :media, controller: "item_media", only: %i[ index create destroy ] do
      patch :move, on: :member
    end
  end

  get "nodes/types", to: "nodes/types#index", as: :node_types
  resources :nodes, only: %i[ index new create destroy ] do
    patch :move, on: :member
    resource :page_settings, only: %i[ edit update ], module: :nodes
    resource :context_menu, only: :show, module: :nodes
    resources :types, only: :index, module: :nodes, as: :child_types
    resource :media_preview, only: :show, module: :nodes
  end
  resources :exhibits, only: %i[ edit update ], concerns: :media_attachable do
    resource :options, only: %i[ edit update ], module: :exhibits
  end
  resources :links, only: %i[ edit update ], concerns: :media_attachable do
    resource :options, only: %i[ edit update ], module: :links
  end
  resources :templates

  get "settings", to: redirect("settings/general"), as: :settings
  namespace :settings do
    resource :general, only: %i[ show update ], controller: "general"
  end
end
