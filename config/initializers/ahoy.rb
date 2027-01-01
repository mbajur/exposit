# Visits are recorded on the server, anonymously and without cookies. Ahoy::Store decides what is stored,
# Exposit::Front::VisitTracking which requests count.
Ahoy.cookies = :none
Ahoy.mask_ips = true
Ahoy.geocode = false

# No endpoint for JavaScript, and nothing recorded by controllers that don't ask for it.
Ahoy.api = false
Ahoy.api_only = true

# Bots that Ahoy, which looks first, doesn't know.
Ahoy.exclude_method = ->(_controller, request) { BotList.include?(request.user_agent) }

# Loads the patterns bots are told by, which takes a third of a second, before the first visitor comes.
Rails.application.config.after_initialize do
  if Rails.application.config.eager_load
    DeviceDetector.new("Mozilla/5.0").then { [ it.bot?, it.name, it.os_name, it.device_type ] }
    BotList.include?("Mozilla/5.0")
  end
end
