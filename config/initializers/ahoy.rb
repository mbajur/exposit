# Visits are recorded by JavaScript on the public pages (exposit/front/visits.js), so that bots which don't run any
# aren't counted, anonymously and without cookies. Ahoy::Store decides what counts and what is stored.
Ahoy.api = true
Ahoy.cookies = :none
Ahoy.mask_ips = true
Ahoy.geocode = false

# Nothing recorded by controllers.
Ahoy.api_only = true

# A page sends one view at a time.
Ahoy.max_events_per_request = 1

# It would empty the session of requests without a token, and with it who is signed in. Ahoy::Store checks where
# requests come from instead.
Ahoy.protect_from_forgery = false

# Bots that run JavaScript, and that Ahoy, which looks first, doesn't know.
Ahoy.exclude_method = ->(_controller, request) { BotList.include?(request.user_agent) }

# Loads the patterns bots are told by, which takes a third of a second, before the first visitor comes.
Rails.application.config.after_initialize do
  if Rails.application.config.eager_load
    DeviceDetector.new("Mozilla/5.0").then { [ it.bot?, it.os_name, it.device_type ] }
    BotList.include?("Mozilla/5.0")
  end
end
