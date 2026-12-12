# {% option_bool "show_captions", default: "true", label: "Show captions" %} – see
# Template::OptionTag. A checkbox; the value is true or false (default false), so formats
# can use `{% if options.show_captions %}`.
class Template::OptionBoolTag < Template::OptionTag
  private
    def build_definition(name, args, kwargs)
      syntax_error("takes only a name and keyword arguments") if args.any?
      default = kwargs.fetch("default", "false")
      syntax_error(%(default of "#{name}" must be "true" or "false")) unless %w[true false].include?(default)

      Template::FormatOption.new(name: name, type: :bool, label: kwargs.fetch("label", name.humanize),
                                 default: default == "true", values: nil)
    end
end
