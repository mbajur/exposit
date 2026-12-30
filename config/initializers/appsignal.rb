# Tells the sites apart in AppSignal. Its settings are in config/appsignal.rb.
ActiveSupport.on_load(:action_controller_base) do
  before_action { Appsignal.add_tags(site: Current.site.domain) if Current.site }
end
