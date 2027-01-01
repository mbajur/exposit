# One view of a public page, not counting a visitor's further ones within half an hour (Ahoy::RecentView).
# Deleted after about two months (MonthlyVisitTotal.archive_old_visits).
class Ahoy::Visit < Exposit::Record
  self.table_name = "ahoy_visits"

  MAX_REFERRER_LENGTH = 500

  belongs_to :site

  class << self
    # The same for a visitor's views of one site in one calendar month, and different for any other site or
    # month. Keyed, so it can't be worked out from an address and a user agent without the server's secret.
    def visitor_token(site:, date:, ip:, user_agent:)
      key = Rails.application.key_generator.generate_key("ahoy/visitor_token", 32)
      OpenSSL::HMAC.hexdigest("SHA256", key, [ site.id, date.strftime("%Y-%m"), Ahoy.mask_ip(ip), user_agent ].join("/"))
    end

    # The address of a page on another website, without its query, fragment and credentials.
    def external_referrer(url, site:)
      uri = URI.parse(url.to_s).normalize
      return if !uri.is_a?(URI::HTTP) || uri.host.blank? || site.host?(uri.host)

      [ "#{uri.origin}#{uri.path}", "#{uri.origin}/" ].find { it.length <= MAX_REFERRER_LENGTH }
    rescue URI::Error
      nil
    end

    # An unsaved MonthlyVisitTotal for each month there are visits in.
    def monthly_totals
      # Written the same way by SQLite and PostgreSQL: 2026-12.
      month = Arel.sql("SUBSTR(CAST(visited_on AS text), 1, 7)")

      group(month).pluck(month, Arel.sql("COUNT(*), COUNT(DISTINCT visitor_token), COUNT(referrer), MIN(visited_on)"))
        .map do |month, visits, uniques, referrals, first_visited_on|
          MonthlyVisitTotal.new(month: "#{month}-01", visits:, uniques:, referrals:, first_visited_on:)
        end
    end
  end
end
