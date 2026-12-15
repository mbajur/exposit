# Set per request from the host (see Exposit::CurrentSite).
class Current < ActiveSupport::CurrentAttributes
  attribute :site
end
