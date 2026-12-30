# Error and performance monitoring. All options: https://docs.appsignal.com/ruby/configuration/options.html
#
# The key comes from APPSIGNAL_PUSH_API_KEY (see config/deploy.yml). Without it nothing starts or is sent.
# The deployed revision is read from KAMAL_VERSION, and /up is ignored by the gem's Rails defaults.
Appsignal.configure do |config|
  config.name = "exposit"
  config.activate_if_environment(:production)

  # Request params are sent with Rails' own filter_parameters applied. Cookies, IP addresses, user agents
  # and referrers aren't in the gem's default request_headers.
  config.send_session_data = false

  # What Rails answers with a 404.
  config.ignore_errors = %w[
    ActionController::RoutingError
    AbstractController::ActionNotFound
    ActiveRecord::RecordNotFound
    ActiveStorage::FileNotFoundError
  ]
end
