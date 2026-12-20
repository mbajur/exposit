module Template::DebugFilters
  # {{ page | debug }} — the same <pre class="debug_dump"> YAML dump as Rails' debug view helper.
  def debug(input)
    ActionController::Base.helpers.debug(Template::DebugFilters.plain(input))
  end

  # What a template can see, as plain data: drops become their fields rather than the records behind them.
  def self.plain(value)
    case value
    when Hash then value.to_h { |key, item| [ key.to_s, plain(item) ] }
    when Array then value.map { plain(_1) }
    when Liquid::Drop then value.respond_to?(:to_h) ? plain(value.to_h) : value.to_s
    when String then String.new(value)
    when Date, Time, ActiveSupport::TimeWithZone then value.iso8601
    when Numeric, true, false, nil then value
    else value.to_s
    end
  end
end
