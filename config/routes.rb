Rails.application.routes.draw do
  # Studio sign in/out (no sign-up or password reset): /users/sign_in, /users/sign_out.
  devise_for :users, only: :sessions, controllers: { sessions: "users/sessions" }

  namespace :studio do
    # Media of anything that includes HasMedia, managed inline on the item's edit page.
    concern :media_attachable do
      resources :media, controller: "item_media", only: %i[ create destroy ] do
        patch :move, on: :member
      end
    end

    resources :sections do
      patch :move, on: :member
      resource :page_settings, only: %i[ edit update ], module: :sections
    end
    resources :section_items, only: [] do
      patch :move, on: :member
    end
    resources :exhibits, concerns: :media_attachable do
      resource :page_settings, only: %i[ edit update ], module: :exhibits
      resource :options, only: %i[ edit update ], module: :exhibits
    end
    resources :templates

    # Settings, each kind on its own page with a shared sub nav; /studio/settings opens the first.
    get "settings", to: redirect("/studio/settings/general"), as: :settings
    namespace :settings do
      resource :general, only: %i[ show update ], controller: "general"
    end
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  mount Shrine.download_endpoint => "/uploads"

  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker


  # Public item pages: /:section_slug/:item_slug. Keep last so it doesn't shadow other routes.
  # Home page: the record set in Settings (Setting#home_resource).
  root "section_items#home"

  # Public pages by SectionItem#materialized_path, e.g. /work/painting/sunset. Must stay
  # last; /rails/* (Active Storage etc., drawn after these routes) is left alone.
  get "*materialized_path", to: "section_items#show", as: :section_item_page, format: false,
    constraints: ->(request) { !request.path.start_with?("/rails/") }
end
