# Which visitors' views of which pages were counted in the last half hour. Deleted soon after, as visits aren't
# to have a time. In the database, as Rails.cache (Solid Cache) lets two requests at once both write a new key,
# with unless_exist as well.
class Ahoy::RecentView < Exposit::Record
  self.table_name = "ahoy_recent_views"

  WINDOW = 30.minutes

  class << self
    # Whether a view counts, which the same visitor's next ones of the page then don't for WINDOW. Of several
    # requests at once one gets true. The visitor token is different on every site.
    def claim(visitor_token:, path:)
      digest = Digest::SHA256.hexdigest("#{visitor_token}#{path}")
      now = Time.current

      insert({ digest: digest, counted_at: now }, returning: :digest).any? ||
        where(digest: digest, counted_at: ..(now - WINDOW)).update_all(counted_at: now) == 1
    end

    # Run hourly (config/recurring.yml).
    def delete_old
      where(counted_at: ..WINDOW.ago).delete_all
    end
  end
end
