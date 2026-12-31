# The numbers on the admin's statistics screen. Days and months are those of the app's time zone.
class Site::Stats
  GRAPH_DAYS = 28
  RECENT_DAYS = 30

  def initialize(site)
    @site = site
    @today = Date.current
  end

  # The day of the first visit, nil before that.
  def since
    months.map(&:first_visited_on).min
  end

  def total_visits
    months.sum(&:visits)
  end

  def total_referrals
    months.sum(&:referrals)
  end

  def average_uniques
    months.empty? ? 0 : months.sum(&:uniques).fdiv(months.size)
  end

  # Newest first: the months whose visits are still there, then the archived ones.
  def months
    @months ||= [ *@site.visits.monthly_totals, *@site.monthly_visit_totals ].sort_by(&:month).reverse
  end

  # Visits by date, oldest first and including the days without any.
  def days
    @days ||= begin
      dates = (@today - (GRAPH_DAYS - 1))..@today
      dates.index_with(0).merge(@site.visits.where(visited_on: dates).group(:visited_on).count)
    end
  end

  # [ path, visits ] pairs, most visited first.
  def popular_pages(limit)
    ranked(recent_visits, :path, limit)
  end

  # [ address, visits ] pairs, most visits first.
  def top_referrers(limit)
    ranked(recent_visits.where.not(referrer: nil), :referrer, limit)
  end

  # [ country code, visits ] pairs, most visits first. The code is nil for the visits it isn't known of.
  def top_countries(limit)
    ranked(recent_visits, :country, limit)
  end

  private
    def recent_visits
      @site.visits.where(visited_on: (@today - (RECENT_DAYS - 1))..@today)
    end

    def ranked(visits, column, limit)
      visits.group(column).order(Arel.sql("COUNT(*) DESC"), column).limit(limit).count.to_a
    end
end
