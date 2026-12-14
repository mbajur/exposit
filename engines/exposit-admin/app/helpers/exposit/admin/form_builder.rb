class Exposit::Admin::FormBuilder < ActionView::Helpers::FormBuilder
  def text_field(method, options = {})
    options[:class] = "input-reset ba b--black-20 mb2 db w-100 system-serif f4 #{options[:class]}"
    super(method, options)
  end

  def url_field(method, options = {})
    options[:class] = "input-reset ba b--black-20 db w-100 system-serif f4 #{options[:class]}"
    super(method, options)
  end

  def label(method, text = nil, options = {}, &block)
    # Rails allows options in place of text: label(:title, class: "x")
    text, options = nil, text if text.is_a?(Hash)
    options = options.dup
    options[:class] = "f6 b db ttl #{options[:class]}"
    super(method, text, options, &block)
  end

  def checkbox_label(method, text = nil, options = {}, &block)
    text, options = nil, text if text.is_a?(Hash)
    options = options.merge(class: "lh-copy ttl")
    # Skip our label's default classes; same call as FormBuilder#label.
    @template.label(@object_name, method, text, objectify_options(options), &block)
  end

  def group(options = {}, &block)
    options[:class] = "mb3 #{options[:class]}"
    @template.tag.div(**options, &block)
  end

  def hint(options = {}, &block)
    options[:class] = "f6 lh-copy black-60 db #{options[:class]}"
    @template.tag.small(**options, &block)
  end

  def checkbox_wrap(options = {}, &block)
    options[:class] = "flex items-start #{options[:class]}"
    @template.tag.div(**options, &block)
  end

  def select(method, choices = nil, options = {}, html_options = {}, &block)
    html_options[:class] = "ba b--black-20 db system-serif f4 w-100 #{html_options[:class]}"
    super(method, choices, options, html_options, &block)
  end
end
