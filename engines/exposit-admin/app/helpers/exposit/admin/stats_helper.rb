module Exposit::Admin::StatsHelper
  GRAPH_HEIGHT = 150

  # In pixels. Any visits at all are seen.
  def stats_bar_height(visits, most)
    visits.zero? ? 0 : (GRAPH_HEIGHT * visits.fdiv(most)).ceil
  end

  # A line at the bottom of a table's cell, as long as the row's share of the most visits. The cell is to be "relative".
  def stats_row_bar(visits, most)
    tag.span(class: "absolute left-0 -bottom-px h-0.5 bg-black", style: "width: #{(100 * visits.fdiv(most)).round(1)}%", aria: { hidden: true })
  end

  # A visited page's address, linked while there is a page at it: it may have been renamed or deleted since.
  def stats_page_link(path)
    stats_live_paths.include?(path) ? link_to(path, path_website_url(path), target: "_blank", rel: "noopener", class: "text-black no-underline hover:underline focus-visible:underline") : path
  end

  # Referrers are whatever visitors' browsers, or anyone else, claimed.
  def stats_referrer_link(address, label = address)
    return label unless address.match?(%r{\Ahttps?://}i)

    link_to label, address, title: address, target: "_blank", rel: "noopener noreferrer", class: "text-black no-underline hover:underline focus-visible:underline"
  end

  def stats_referrer_host(address)
    URI.parse(address).host.presence || address
  rescue URI::Error
    address
  end

  def stats_country_name(code)
    code ? t("exposit.admin.countries.#{code}", default: code) : "unknown"
  end

  private
    def stats_live_paths
      @stats_live_paths ||= Current.site.then do |site|
        paths = site.nodes.where(materialized_path: @pages.map(&:first)).pluck(:materialized_path).to_set
        site.home_resource_id ? paths << "/" : paths
      end
    end
end
