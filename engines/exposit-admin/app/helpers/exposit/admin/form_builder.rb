class Exposit::Admin::FormBuilder < ActionView::Helpers::FormBuilder
  def text_field(method, options = {})
    options[:class] = "appearance-none border border-black/20 mb-2 block w-full font-serif text-xl #{options[:class]}"
    super(method, options)
  end

  def url_field(method, options = {})
    options[:class] = "appearance-none border border-black/20 block w-full font-serif text-xl #{options[:class]}"
    super(method, options)
  end

  def label(method, text = nil, options = {}, &block)
    # Rails allows options in place of text: label(:title, class: "x")
    text, options = nil, text if text.is_a?(Hash)
    options = options.dup
    options[:class] = "text-sm font-bold block lowercase #{options[:class]}"
    super(method, text, options, &block)
  end

  def checkbox_label(method, text = nil, options = {}, &block)
    text, options = nil, text if text.is_a?(Hash)
    options = options.merge(class: "leading-normal lowercase max-md:inline-block max-md:py-2.5")
    # Skip our label's default classes; same call as FormBuilder#label.
    @template.label(@object_name, method, text, objectify_options(options), &block)
  end

  def group(options = {}, &block)
    options[:class] = "mb-4 #{options[:class]}"
    @template.tag.div(**options, &block)
  end

  def hint(options = {}, &block)
    options[:class] = "text-sm leading-normal text-black/60 block #{options[:class]}"
    @template.tag.small(**options, &block)
  end

  def checkbox_wrap(options = {}, &block)
    options[:class] = "flex items-start max-md:[&>input]:mt-2.5 #{options[:class]}"
    @template.tag.div(**options, &block)
  end

  def select(method, choices = nil, options = {}, html_options = {}, &block)
    html_options[:class] = "border border-black/20 block font-serif text-xl w-full #{html_options[:class]}"
    super(method, choices, options, html_options, &block)
  end
end
