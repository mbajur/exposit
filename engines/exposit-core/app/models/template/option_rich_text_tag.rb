# {% option_rich_text "intro", default: "<p>Hello</p>", label: "Intro" %}
class Template::OptionRichTextTag < Template::OptionTag
  private
    def build_definition(name, args, kwargs)
      syntax_error("takes only a name and keyword arguments") if args.any?
      Template::FormatOption.new(name: name, type: :rich_text, label: kwargs.fetch("label", name.humanize),
                                 default: kwargs.fetch("default", ""), values: nil)
    end
end
