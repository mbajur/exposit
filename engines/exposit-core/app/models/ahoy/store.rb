# What Ahoy calls with what browsers send to its endpoints. A page view comes as the event "$view" and is stored
# as an Ahoy::Visit, unless one of the same visitor and page was within the last half hour (Ahoy::RecentView).
# Ahoy's own visits need cookies, so nothing is recorded for them, nor for other events.
#
# Anyone can send anything, so of the event only the page, if there is one at that path, and the referrer are
# used. The site, the visitor and the time are those of the request.
class Ahoy::Store < Ahoy::BaseStore
  PAGE_PATH = %r{\A/[a-z0-9/-]*\z}

  def track_event(data)
    # Before asking for the user, who is signed out without a site.
    site = Current.site = Site.for_host(request.host)
    return unless data[:name] == "$view" && site && !site.private_site? && same_origin? && !controller.user_signed_in?

    properties = data[:properties]
    path = page_path(properties["page"], site) if properties.is_a?(Hash)
    record_view(site, path, properties["referrer"]) if path
  end

  # Visits aren't linked to users, also not on sign-in.
  def user
  end

  private
    def record_view(site, path, referrer)
      date = Date.current
      visitor_token = Ahoy::Visit.visitor_token(site: site, date: date, ip: request.remote_ip, user_agent: request.user_agent)

      # Together, so that a view which can't be saved isn't taken for counted.
      Ahoy::Visit.transaction do
        next unless Ahoy::RecentView.claim(visitor_token: visitor_token, path: path)

        Ahoy::Visit.create!(
          site: site,
          visited_on: date,
          visitor_token: visitor_token,
          path: path,
          referrer: Ahoy::Visit.external_referrer(referrer, site: site),
          country: CountryDatabase.country(request.remote_ip)
        )
      end
    end

    # Sent by a page of this host, not by another website. In place of Rails' CSRF protection, for which every
    # public page would need a session and its cookie. Origin is "null" on pages that ask for no referrers, and
    # Sec-Fetch-Site is left out without HTTPS.
    def same_origin?
      request.headers["Sec-Fetch-Site"] == "same-origin" || request.origin == request.base_url
    end

    # As the website's routes read it, with /a/ and //a being /a. Nil if the site has no page there.
    def page_path(address, site)
      path = "/#{address.to_s.scrub.split("/").compact_blank.join("/")}"
      path if path.match?(PAGE_PATH) && site.node_at(path)
    end
end
