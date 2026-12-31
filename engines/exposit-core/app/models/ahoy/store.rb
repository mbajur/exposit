# What Ahoy calls to record a visit. Every page view is one, and of what Ahoy gathers only the time is
# used: its IP address and user agent aren't stored, nor its visitor token, which never changes and which
# a request can set with a header.
class Ahoy::Store < Ahoy::DatabaseStore
  def track_visit(data)
    date = data.fetch(:started_at).to_date
    site = Current.site

    Ahoy::Visit.create!(
      site: site,
      visited_on: date,
      visitor_token: Ahoy::Visit.visitor_token(site: site, date: date, ip: request.remote_ip, user_agent: request.user_agent),
      path: "/#{request.path_parameters[:materialized_path]}",
      referrer: Ahoy::Visit.external_referrer(request.referer, site: site),
      country: CountryDatabase.country(request.remote_ip)
    )
  end

  # Ahoy would look for a visit to continue.
  def visit
  end

  # Visits aren't linked to users, also not on sign-in.
  def user
  end

  def authenticate(_)
  end
end
