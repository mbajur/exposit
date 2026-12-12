module TemplatesHelper
  # "image_size (sm | lg, default sm)" / "caption (text, default "Hi")" for template pages.
  def format_option_summary(option)
    details = case option.type
    when :enum then "#{option.values.join(' | ')}, default #{option.default}"
    when :bool then "yes/no, default #{option.default ? 'yes' : 'no'}"
    else [ "text", (%(default "#{option.default}") if option.default.present?) ].compact.join(", ")
    end
    safe_join([ tag.code(option.name), " (#{details})" ])
  end
end
