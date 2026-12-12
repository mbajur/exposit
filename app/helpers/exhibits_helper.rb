module ExhibitsHelper
  # Options for an exhibit's format select: the {% format %} keys of the active template,
  # plus the exhibit's current key if that template doesn't define it (so saving the form
  # doesn't silently drop it).
  def exhibit_format_options(exhibit, template = ::Template.active)
    keys = template&.format_keys || []
    options = keys.map { |key| [ key, key ] }
    if exhibit.format_key && keys.exclude?(exhibit.format_key)
      options << [ "#{exhibit.format_key} (not in the active template)", exhibit.format_key ]
    end
    options_for_select(options, exhibit.format_key)
  end

  # Explains what will be rendered when that isn't obvious from the select; nil otherwise.
  def exhibit_format_hint(exhibit, template = ::Template.active)
    if template.nil?
      "There's no active template; formats are defined in the active template."
    elsif exhibit.format_key && template.format_keys.exclude?(exhibit.format_key)
      %(The active template "#{template.name}" doesn't define this format, so its "#{::Template::DEFAULT_FORMAT}" format is used.)
    elsif template.format_keys.empty?
      %(The active template "#{template.name}" doesn't define any formats yet.)
    end
  end
end
