# Resolves the site from the request's host. Unknown hosts get a plain 404.
module Exposit::CurrentSite
  extend ActiveSupport::Concern

  included do
    prepend_before_action :set_current_site
  end

  private
    def set_current_site
      Current.site = Site.for_host(request.host)
      render file: Rails.public_path.join("404.html"), layout: false, status: :not_found unless Current.site
    end
end
