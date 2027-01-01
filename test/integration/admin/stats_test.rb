require "test_helper"

class AdminStatsTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site(domain: "example.com")
    @other = create_site(domain: "other.com")
    host! "example.com"
    travel_to Time.utc(2026, 12, 31, 12)
    sign_in create_user(@site)
  end

  test "signed-out visitors are sent to sign in" do
    delete exposit_admin.destroy_user_session_path

    [ exposit_admin.stats_path, exposit_admin.pages_stats_path, exposit_admin.referrers_stats_path, exposit_admin.countries_stats_path ].each do |path|
      get path
      assert_redirected_to exposit_admin.new_user_session_path
    end
  end

  test "without any visits" do
    get exposit_admin.stats_path

    assert_response :success
    assert_equal [ "no visits yet", "0", "0", "0.00" ], summary
    assert_equal 28, css_select("ol li").size
    assert_select "ol li div.bg-\\[\\#f3f3f3\\][style='height: 20px']", text: "0", count: 28
    assert_equal [ [ "No visits yet" ], [ "None yet" ], [ "None yet" ], [ "None yet" ] ], tables.map(&:flatten)

    [ exposit_admin.pages_stats_path, exposit_admin.referrers_stats_path, exposit_admin.countries_stats_path ].each do |path|
      get path
      assert_equal [ [ [ "None yet" ] ] ], tables
    end
  end

  test "credits the list of bots" do
    get exposit_admin.stats_path

    assert_select "a[href=?]", "https://github.com/monperrus/crawler-user-agents"
  end

  test "is in the menu" do
    get exposit_admin.stats_path

    assert_select "#admin-menu a[aria-current=page][href=?]", exposit_admin.stats_path, text: "Stats"
  end

  test "the totals include archived months and the ones still raw, of this site only" do
    @site.monthly_visit_totals.create!(month: "2026-09-01", first_visited_on: "2026-09-12", visits: 1000, uniques: 40, referrals: 7)
    @other.monthly_visit_totals.create!(month: "2026-08-01", first_visited_on: "2026-08-01", visits: 5, uniques: 5, referrals: 5)
    create_visit @site, "2026-11-30", "a"
    create_visit @site, "2026-12-01", "b", referrer: "https://example.org/"
    create_visit @site, "2026-12-31", "b"
    create_visit @other, "2026-12-31", "c"

    get exposit_admin.stats_path

    assert_equal [ "12 September 2026", "1,003", "8", "14.00" ], summary
    assert_equal [ %w[ 2026-12 2 1 1 ], %w[ 2026-11 1 1 0 ], %w[ 2026-09 1,000 40 7 ] ], tables.first
  end

  test "the graph shows the last 28 days, oldest first" do
    create_visit @site, "2026-12-03", "too old"
    create_visit @site, "2026-12-04", "a"
    2.times { create_visit @site, "2026-12-26", "a" }
    4.times { create_visit @site, "2026-12-31", "a" }

    get exposit_admin.stats_path

    bars = css_select("ol li").map do |li|
      bar = li.at_css("[style]")
      [ li.at_css("[aria-hidden] > :last-child").text, bar.text, bar["style"][/\d+/].to_i, bar["class"][/#\h+/], li.at_css(".sr-only").text ]
    end
    assert_equal [ "04", "1", 58, "#6adceb", "Friday, 4 December: 1 visit" ], bars.first
    assert_equal [ "05", "0", 20, "#f3f3f3", "Saturday, 5 December: 0 visits" ], bars.second
    assert_equal [ "26", "2", 95, "#ccc", "Saturday, 26 December: 2 visits" ], bars[22]
    assert_equal [ "31", "4", 170, "#0c0", "Thursday, 31 December: 4 visits" ], bars.last
  end

  test "popular pages of the past 30 days, linked while they exist" do
    page = create_exhibit(@site, title: "Projects", published: true)
    create_exhibit(@site, title: "Home", home: true)
    3.times { create_visit @site, "2026-12-02", "a", path: "/projects" }
    2.times { create_visit @site, "2026-12-31", "a", path: "/deleted" }
    create_visit @site, "2026-12-31", "a", path: "/"
    9.times { create_visit @site, "2026-12-01", "a", path: "/long-ago" }

    get exposit_admin.stats_path
    assert_equal [ %w[ /projects 3 ], %w[ /deleted 2 ], %w[ / 1 ] ], tables.second[0..2]
    assert_select "td a[href=?]", "http://example.com/projects", text: "/projects"
    assert_select "td a[href=?]", "http://example.com/", text: "/"
    assert_select "td a", text: "/deleted", count: 0

    page.update!(slug: "works")
    get exposit_admin.pages_stats_path
    assert_equal [ %w[ /projects 3 ], %w[ /deleted 2 ], %w[ / 1 ] ], tables.first
    assert_select "td a", count: 1
  end

  test "ten rows, and all of them behind more" do
    12.times do |i|
      create_visit @site, "2026-12-31", "a", path: "/page-#{i}", referrer: "https://host#{i}.org/x"
    end

    get exposit_admin.stats_path
    assert_equal [ 11, 11 ], tables[1..2].map(&:size)
    assert_select "a[href=?]", exposit_admin.pages_stats_path, text: "more: popular pages"
    assert_select "a[href=?]", exposit_admin.referrers_stats_path, text: "more: top 10 referrers"

    [ exposit_admin.pages_stats_path, exposit_admin.referrers_stats_path ].each do |path|
      get path
      assert_equal 12, tables.first.size
    end
  end

  test "referrers are links to other websites only, and escaped" do
    2.times { create_visit @site, "2026-12-31", "a", referrer: "https://example.org/a'b&c" }
    create_visit @site, "2026-12-31", "a", referrer: "javascript:alert(1)//<script>"

    get exposit_admin.stats_path
    assert_select "td a[href=?][rel='noopener noreferrer']", "https://example.org/a'b&c", text: "example.org"

    get exposit_admin.referrers_stats_path
    assert_select "td a[href=?][rel='noopener noreferrer']", "https://example.org/a'b&c", text: "https://example.org/a'b&c"
    assert_select "td a", count: 1
    assert_includes response.body, "javascript:alert(1)//&lt;script&gt;"
  end

  test "countries of the past 30 days by name, unknown ones included" do
    3.times { create_visit @site, "2026-12-31", "a", country: "NO" }
    2.times { create_visit @site, "2026-12-02", "a" }
    create_visit @site, "2026-12-31", "a", country: "QQ"
    create_visit @site, "2026-12-01", "a", country: "PL"
    create_visit @other, "2026-12-31", "a", country: "DE"
    rows = [ %w[ Norway 3 ], %w[ unknown 2 ], %w[ QQ 1 ] ]

    get exposit_admin.stats_path
    assert_equal [ *rows, [ "", "more: top 10 countries" ] ], tables.fourth

    get exposit_admin.countries_stats_path
    assert_equal [ rows ], tables
  end

  private
    def summary
      css_select("dl dd").map { it.text.strip }
    end

    # The text of each table's rows, less the header's.
    def tables
      css_select("table").map { |table| table.css("tbody tr").map { |row| row.css("td").map { it.text.strip } } }
    end
end
