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
    assert_select "h1", text: "Statistics"
    assert_select "p", text: /\ANo visits yet\./
    assert_select "dl, ol, table, h2", count: 0

    [ exposit_admin.pages_stats_path, exposit_admin.referrers_stats_path, exposit_admin.countries_stats_path ].each do |path|
      get path
      assert_response :success
      assert_select "p", text: "None in the past 30 days."
      assert_select "table", count: 0
    end
  end

  test "without any visits lately" do
    @site.monthly_visit_totals.create!(month: "2026-09-01", first_visited_on: "2026-09-12", visits: 10, uniques: 4, referrals: 7)

    get exposit_admin.stats_path

    assert_equal [ "10", "7", "4", "12 Sep 2026" ], summary
    assert_equal [ [ "0", 0 ] ] * 28, bars.map { it[1..2] }
    assert_equal [ [ [ "Sep 2026", "10", "4", "7" ] ] ], tables
    assert_select "p", text: "None in the past 30 days.", count: 3
  end

  test "a single visit" do
    create_visit @site, "2026-12-31", "a"

    get exposit_admin.stats_path

    assert_equal [ "1", "0", "1", "31 Dec 2026" ], summary
    assert_equal [ "1", 150 ], bars.last[1..2]
    assert_select "span", text: "past 28 days, 1 visit"
    assert_equal [ [ [ "/", "1" ] ], [ [ "unknown", "1" ] ], [ [ "Dec 2026", "1", "1", "0" ] ] ], tables
  end

  test "credits the list of bots" do
    get exposit_admin.stats_path

    assert_select "a[href=?]", "https://github.com/monperrus/crawler-user-agents"
  end

  test "credits the country data, as its licence asks, where countries are shown" do
    create_visit @site, "2026-12-31", "a", country: "NO"

    [ exposit_admin.stats_path, exposit_admin.countries_stats_path ].each do |path|
      get path
      assert_select "a[href=?]", "https://db-ip.com", text: "IP Geolocation by DB-IP"
    end
  end

  test "tabs lead to the parts" do
    paths = [ exposit_admin.stats_path, exposit_admin.pages_stats_path, exposit_admin.referrers_stats_path, exposit_admin.countries_stats_path ]

    paths.each do |path|
      get path
      assert_equal paths, css_select("nav[aria-label='Statistics sections'] a").map { it["href"] }
      assert_select "nav[aria-label='Statistics sections'] a[aria-current=page]", count: 1 do |(link)|
        assert_equal path, link["href"]
      end
    end
  end

  test "is in the menu" do
    get exposit_admin.stats_path

    assert_select "#admin-menu a[aria-current=page][href=?]", exposit_admin.stats_path, text: "Stats"
    assert_equal [ "Index", "Template", "Stats", "Settings", "Website ↗" ], css_select("#admin-menu a").map(&:text)
  end

  test "the totals include archived months and the ones still raw, of this site only" do
    @site.monthly_visit_totals.create!(month: "2026-09-01", first_visited_on: "2026-09-12", visits: 1000, uniques: 40, referrals: 7)
    @other.monthly_visit_totals.create!(month: "2026-08-01", first_visited_on: "2026-08-01", visits: 5, uniques: 5, referrals: 5)
    create_visit @site, "2026-11-30", "a"
    create_visit @site, "2026-12-01", "b", referrer: "https://example.org/"
    create_visit @site, "2026-12-31", "b"
    create_visit @other, "2026-12-31", "c"

    get exposit_admin.stats_path

    assert_equal [ "1,003", "8", "14", "12 Sep 2026" ], summary
    assert_equal [ [ "Dec 2026", "2", "1", "1" ], [ "Nov 2026", "1", "1", "0" ], [ "Sep 2026", "1,000", "40", "7" ] ], tables.last
    assert_select "td time[datetime='2026-09']", text: "Sep 2026"
    assert_equal [ "0.2%", "0.1%", "100.0%" ], row_bars(css_select("table").last)
  end

  test "the graph shows the last 28 days, oldest first" do
    create_visit @site, "2026-12-03", "too old"
    create_visit @site, "2026-12-04", "a"
    2.times { create_visit @site, "2026-12-26", "a" }
    4.times { create_visit @site, "2026-12-31", "a" }

    get exposit_admin.stats_path

    assert_equal [ "Fri4", "1", 38, "bg-black", "Friday, 4 December: 1 visit" ], bars.first
    assert_equal [ "Sat5", "0", 0, "bg-muted", "Saturday, 5 December: 0 visits" ], bars.second
    assert_equal [ "Sat26", "2", 75, "bg-muted", "Saturday, 26 December: 2 visits" ], bars[22]
    assert_equal [ "Thu31", "4", 150, "bg-black", "Today, Thursday, 31 December: 4 visits" ], bars.last
    assert_equal 28, bars.size
  end

  test "popular pages of the past 30 days, linked while they exist" do
    page = create_exhibit(@site, title: "Projects", published: true)
    create_exhibit(@site, title: "Home", home: true)
    3.times { create_visit @site, "2026-12-02", "a", path: "/projects" }
    2.times { create_visit @site, "2026-12-31", "a", path: "/deleted" }
    create_visit @site, "2026-12-31", "a", path: "/"
    9.times { create_visit @site, "2026-12-01", "a", path: "/long-ago" }

    get exposit_admin.stats_path
    assert_equal [ %w[ /projects 3 ], %w[ /deleted 2 ], %w[ / 1 ] ], tables.first
    assert_equal [ "100.0%", "66.7%", "33.3%" ], row_bars(css_select("table").first)
    assert_select "td a[href=?]", "http://example.com/projects", text: "/projects"
    assert_select "td a[href=?]", "http://example.com/", text: "/"
    assert_select "td a", text: "/deleted", count: 0

    page.update!(slug: "works")
    get exposit_admin.pages_stats_path
    assert_equal [ %w[ /projects 3 ], %w[ /deleted 2 ], %w[ / 1 ] ], tables.first
    assert_select "td a", count: 1
  end

  test "ten rows, and all of them behind a link" do
    12.times do |i|
      create_visit @site, "2026-12-31", "a", path: "/page-#{i}", referrer: "https://host#{i}.org/x"
    end

    get exposit_admin.stats_path
    assert_equal [ 10, 10 ], tables[0..1].map(&:size)
    assert_select "a[href=?]", exposit_admin.pages_stats_path, text: "all pages"
    assert_select "a[href=?]", exposit_admin.referrers_stats_path, text: "all referrers"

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
    assert_equal rows, tables.second

    get exposit_admin.countries_stats_path
    assert_equal [ rows ], tables
  end

  private
    def summary
      css_select("dl dd").map { it.text.strip }
    end

    # Label, number, height, colour and what is read out of each day in the graph.
    def bars
      css_select("ol li").map do |li|
        bar = li.at_css("[style]")
        [ li.css("[aria-hidden] > :not(:first-child)").map { it.text.strip }.join, bar.previous_element.text, bar["style"][/\d+/].to_i, bar["class"][/bg-\w+/], li.at_css(".sr-only").text ]
      end
    end

    # How long the line under each row of a table is.
    def row_bars(table)
      table.css("td [aria-hidden]").map { it["style"][/[\d.]+%/] }
    end

    # The text of each table's rows, less the header's.
    def tables
      css_select("table").map { |table| table.css("tbody tr").map { |row| row.css("td").map { it.text.strip } } }
    end
end
