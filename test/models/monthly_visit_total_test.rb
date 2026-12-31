require "test_helper"

class MonthlyVisitTotalTest < ActiveSupport::TestCase
  setup do
    @site = create_site(domain: "example.com")
    @other = create_site(domain: "other.com")
    travel_to Time.utc(2026, 12, 31, 12)
  end

  test "keeps this month's and the two before it's visits, and the totals of older ones" do
    create_visit @site, "2026-08-31", "a"
    create_visit @site, "2026-09-02", "a", referrer: "https://example.org/"
    create_visit @site, "2026-09-02", "a"
    create_visit @site, "2026-09-30", "b"
    create_visit @site, "2026-10-01", "a"
    create_visit @site, "2026-12-31", "a"
    create_visit @other, "2026-09-05", "a"

    MonthlyVisitTotal.archive_old_visits

    assert_equal [ [ "2026-08-01", "2026-08-31", 1, 1, 0 ], [ "2026-09-01", "2026-09-02", 3, 2, 1 ] ], totals(@site)
    assert_equal [ [ "2026-09-01", "2026-09-05", 1, 1, 0 ] ], totals(@other)
    assert_equal %w[ 2026-10-01 2026-12-31 ], @site.visits.order(:visited_on).pluck(:visited_on).map(&:iso8601)
    assert_empty @other.visits.reload
  end

  test "running it again changes nothing, and visits found later are added" do
    create_visit @site, "2026-09-02", "a"
    2.times { MonthlyVisitTotal.archive_old_visits }
    assert_equal [ [ "2026-09-01", "2026-09-02", 1, 1, 0 ] ], totals(@site)

    create_visit @site, "2026-09-01", "b", referrer: "https://example.org/"
    MonthlyVisitTotal.archive_old_visits
    assert_equal [ [ "2026-09-01", "2026-09-01", 2, 2, 1 ] ], totals(@site)
  end

  test "deletes no visits when their total can't be saved" do
    create_visit @site, "2026-09-02", "a"
    MonthlyVisitTotal.before_save { throw :abort }

    assert_raises(ActiveRecord::RecordNotSaved) { MonthlyVisitTotal.archive_old_visits }
    assert_equal 1, @site.visits.count
  ensure
    MonthlyVisitTotal.reset_callbacks(:save)
  end

  test "production runs it" do
    commands = Rails.application.config_for(:recurring, env: :production).values.pluck(:command)

    assert_includes commands, "MonthlyVisitTotal.archive_old_visits"
  end

  private
    def totals(site)
      site.monthly_visit_totals.order(:month).map { |t| [ t.month.iso8601, t.first_visited_on.iso8601, t.visits, t.uniques, t.referrals ] }
    end
end
