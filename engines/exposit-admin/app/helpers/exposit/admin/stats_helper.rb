module Exposit::Admin::StatsHelper
  GRAPH_HEIGHT = 150
  EMPTY_BAR_HEIGHT = 20

  # The colour of a day's bar in the graph.
  def stats_bar_class(date, visits)
    if visits.zero? then "bg-[#f3f3f3]"
    elsif date == Date.current then "bg-[#0c0]"
    elsif date.on_weekend? then "bg-[#ccc]"
    else "bg-[#6adceb]"
    end
  end

  def stats_bar_height(visits, most)
    EMPTY_BAR_HEIGHT + (visits.zero? ? 0 : (GRAPH_HEIGHT * visits.fdiv(most)).round)
  end

  # A visited page's address, linked while there is a page at it: it may have been renamed or deleted since.
  def stats_page_link(path)
    stats_live_paths.include?(path) ? link_to(path, path_website_url(path), target: "_blank", rel: "noopener", class: "text-black no-underline hover:underline") : path
  end

  # Referrers are whatever visitors' browsers, or anyone else, claimed.
  def stats_referrer_link(address, label = address)
    return label unless address.match?(%r{\Ahttps?://}i)

    link_to label, address, title: address, target: "_blank", rel: "noopener noreferrer", class: "text-black no-underline hover:underline"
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
