Exposit::Admin::Engine.routes.draw do
  devise_for :users, class_name: "User", module: :devise, only: :sessions,
    controllers: { sessions: "exposit/admin/sessions" }

  root to: redirect("nodes")

  concern :blockable do
    resources :blocks, only: %i[ index new create edit update destroy ] do
      patch :move, on: :member
    end
    resource :block_selection, only: %i[ show destroy ]
  end

  get "nodes/types", to: "nodes/types#index", as: :node_types
  resources :nodes, only: %i[ index new create destroy ] do
    patch :move, on: :member
    resource :page_settings, only: %i[ edit update ], module: :nodes
    resource :context_menu, only: :show, module: :nodes
    resources :types, only: :index, module: :nodes, as: :child_types
    resource :media_preview, only: :show, module: :nodes
  end
  # Each node type's edit page, plus blocks and format options where the type has them.
  Node.types.each do |type|
    route_key = type.model_name.route_key
    resources route_key, only: %i[ edit update ], concerns: (:blockable if type.has_blocks?) do
      resource :options, only: %i[ edit update ], module: route_key if type.has_format?
    end
  end
  resources :templates do
    patch :activate, on: :member
  end

  resource :stats, only: :show do
    get :pages
    get :referrers
    get :countries
  end

  get "settings", to: redirect("settings/general"), as: :settings
  namespace :settings do
    resource :general, only: %i[ show update ], controller: "general"
  end
end
