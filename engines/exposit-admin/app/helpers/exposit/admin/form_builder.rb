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
    options[:class] = "f6 b db ttl #{options[:class]}"
    super(method, text, options, &block)
  end

  def group(options = {}, &block)
    options[:class] = "mb3 #{options[:class]}"
    @template.tag.div(**options, &block)
  end

  def select(method, choices = nil, options = {}, html_options = {}, &block)
    html_options[:class] = "ba b--black-20 db system-serif f4 w-100 #{html_options[:class]}"
    super(method, choices, options, html_options, &block)
  end
end
