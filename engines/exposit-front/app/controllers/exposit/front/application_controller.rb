module Exposit::Front
  class ApplicationController < ActionController::Base
    include Exposit::CurrentSite

    # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
    allow_browser versions: :modern
  end
end
