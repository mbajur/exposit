Indexpo::Front::Engine.routes.draw do
  root "nodes#home"

  # /rails/* is drawn after the host's routes (Active Storage etc.).
  get "*materialized_path", to: "nodes#show", as: :node, format: false,
    constraints: ->(request) { !request.path.start_with?("/rails/") }
end
