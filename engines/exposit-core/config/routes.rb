Rails.application.routes.draw do
  # Under /rails/ like Active Storage's own, which no page's path can take.
  get "/rails/favicons/:signed_id/*filename", to: "exposit/favicons#show", as: :site_favicon, format: false
end
