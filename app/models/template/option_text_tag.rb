# {% option_text "caption", default: "Hello", label: "Caption" %} – see Template::OptionTag.
class Template::OptionTextTag < Template::OptionTag
  private
    def build_definition(name, args, kwargs)
      syntax_error("takes only a name and keyword arguments") if args.any?
      Template::FormatOption.new(name: name, type: :text, label: kwargs.fetch("label", name.humanize),
                                 default: kwargs.fetch("default", ""), values: nil)
    end
end
