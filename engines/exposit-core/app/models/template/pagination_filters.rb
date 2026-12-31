module Template::PaginationFilters
  # {{ paginate | default_pagination }}
  # {{ paginate | default_pagination: previous: "Newer", next: "Older", anchor: "photos" }}
  #
  # Shopify's markup and classes, in a nav and with the current page marked for screen readers.
  def default_pagination(input, options = {})
    return "" unless input.is_a?(Hash) && input["parts"].present?
    options = {} unless options.is_a?(Hash)

    link = ->(part, title: part["title"], **attributes) do
      url = options["anchor"].present? ? "#{part["url"]}##{ERB::Util.url_encode(options["anchor"])}" : part["url"]
      ActionController::Base.helpers.link_to(title.to_s.html_safe, url, attributes)
    end

    items = input["parts"].map do |part|
      if part["is_link"]
        %(<span class="page">#{link.(part)}</span>)
      elsif part["title"] == input["current_page"].to_s
        %(<span class="page current" aria-current="page">#{part["title"]}</span>)
      else
        %(<span class="deco">#{part["title"]}</span>)
      end
    end
    { "previous" => "prev", "next" => "next" }.each do |key, name|
      next unless (part = input[key])

      item = %(<span class="#{name}">#{link.(part, title: options[key].presence || part["title"], rel: name)}</span>)
      key == "previous" ? items.unshift(item) : items.push(item)
    end

    %(<nav aria-label="Pagination">#{items.join(" ")}</nav>)
  end
end
