# What is left of a month's visits once they are deleted.
class MonthlyVisitTotal < Exposit::Record
  belongs_to :site

  # Replaces the visits of all but this month and the two before it with their totals. Whole months only, as
  # unique visitors can't be added up. Run daily (config/recurring.yml).
  def self.archive_old_visits
    first_kept_day = Date.current.beginning_of_month - 2.months

    Site.find_each do |site|
      # Keeps a second run waiting, but not the visits being recorded: they lock the site's key only.
      site.with_lock("FOR NO KEY UPDATE") do
        old_visits = site.visits.where(visited_on: ...first_kept_day)
        old_visits.monthly_totals.each { |total| site.monthly_visit_totals.find_or_initialize_by(month: total.month).add(total) }
        old_visits.delete_all
      end
    end
  end

  # A month normally comes once, but visits that turn up later must not be lost, nor stop the job.
  def add(total)
    self.first_visited_on = [ first_visited_on, total.first_visited_on ].compact.min
    self.visits += total.visits
    self.uniques += total.uniques
    self.referrals += total.referrals
    save!
  end
end
