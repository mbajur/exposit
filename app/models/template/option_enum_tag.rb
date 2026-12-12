# {% option_enum "image_size", "sm", "lg", default: "lg", label: "Image size" %} – see
# Template::OptionTag. The default is the first value unless given.
class Template::OptionEnumTag < Template::OptionTag
  private
    def build_definition(name, values, kwargs)
      syntax_error(%("#{name}" needs at least one value)) if values.empty?
      if (dupes = values.tally.select { |_, count| count > 1 }.keys).any?
        syntax_error(%("#{name}" lists #{dupes.map { %("#{_1}") }.join(', ')} more than once))
      end
      default = kwargs.fetch("default", values.first)
      syntax_error(%(default "#{default}" of "#{name}" isn't one of its values)) unless values.include?(default)

      Template::FormatOption.new(name: name, type: :enum, label: kwargs.fetch("label", name.humanize),
                                 default: default, values: values.freeze)
    end
end
