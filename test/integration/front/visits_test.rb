require "test_helper"

class FrontVisitsTest < ActionDispatch::IntegrationTest
  CHROME = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36".freeze
  GOOGLEBOT = "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)".freeze

  setup do
    @site = create_site(domain: "example.com")
    @site.templates.create!(name: "Active", layout: "<h1>{{ page.title }}</h1>", active: true)
    @page = create_exhibit(@site, title: "Projects", published: true)
    host! "example.com"
  end

  test "stores the site, day, page, referrer and a token, and nothing else" do
    travel_to Time.utc(2026, 12, 31, 23, 59) do
      visit "/projects?utm_source=x", "Referer" => "https://news.example.org/a/b?user=1#top"
    end

    assert_response :success
    recorded = Ahoy::Visit.sole
    assert_equal %w[ country id path referrer site_id visited_on visitor_token ], Ahoy::Visit.column_names.sort
    assert_equal [ @site, Date.new(2026, 12, 31), "/projects", "https://news.example.org/a/b" ],
      [ recorded.site, recorded.visited_on, recorded.path, recorded.referrer ]
    assert_match(/\A\h{64}\z/, recorded.visitor_token)
  end

  test "the home page and other forms of an address are the same page" do
    @page.update!(home: true)

    visit "/"
    visit "/projects/"
    visit "//projects"

    assert_equal %w[ / /projects /projects ], Ahoy::Visit.order(:id).pluck(:path)
  end

  test "sets no cookies, also for visitors who come back or have an old one of Ahoy's" do
    visit "/projects"
    assert_nil response.headers["Set-Cookie"]

    visit "/projects"
    assert_nil response.headers["Set-Cookie"]
    assert_empty cookies.to_hash

    visit "/missing"
    assert_nil response.headers["Set-Cookie"]
    assert_equal 2, Ahoy::Visit.count
  end

  test "every page view counts, and a visitor is one all month" do
    visit "/projects", "REMOTE_ADDR" => "203.0.113.7"
    visit "/projects", "REMOTE_ADDR" => "203.0.113.7"
    visit "/projects", "REMOTE_ADDR" => "198.51.100.7"

    assert_equal 3, Ahoy::Visit.count
    assert_equal 2, Ahoy::Visit.distinct.count(:visitor_token)
  end

  test "the country is that of the visitor's address, behind Cloudflare or not, and no header's" do
    with_country_database do
      visit "/projects", "X-Forwarded-For" => "203.0.113.7", "CF-IPCountry" => "DE"
      visit "/projects", "X-Forwarded-For" => "188.114.96.11", "CF-Connecting-IP" => "2001:db8::7"
      visit "/projects", "X-Forwarded-For" => "198.51.100.7"
    end
    visit "/projects", "X-Forwarded-For" => "203.0.113.7"

    assert_equal [ "PL", "NO", nil, nil ], Ahoy::Visit.order(:id).pluck(:country)
  end

  test "a request can't choose its visitor token" do
    visit "/projects", "Ahoy-Visitor" => "chosen", "Ahoy-Visit" => "chosen"

    assert_match(/\A\h{64}\z/, Ahoy::Visit.sole.visitor_token)
  end

  test "only pages shown count" do
    media = create_media_block(@page).blockable
    @site.update!(favicon: uploaded("pixel.png", "image/png"))

    assert_no_difference -> { Ahoy::Visit.count } do
      [ "/missing", "/wp-login.php", "/up", "/robots.txt", media.path, @site.favicon_url, "/admin/users/sign_in" ].each { visit it }

      visit "http://www.example.com/projects"
      assert_response :moved_permanently
      visit "http://other.example/projects"
      assert_response :not_found
      head "http://example.com/projects", headers: { "User-Agent" => CHROME }
      assert_response :success
    end
  end

  test "a website that can't be shown doesn't count" do
    @site.templates.active.update!(active: false)
    visit "/projects"
    assert_response :service_unavailable

    @site.update!(private_site: true)
    visit "/projects"
    assert_response :service_unavailable

    assert_empty Ahoy::Visit.all
  end

  test "bots and prefetches don't count" do
    [ GOOGLEBOT, "curl/8.7.1", "", nil ].each { visit "/projects", "User-Agent" => it }
    [ [ "Sec-Purpose", "prefetch" ], [ "Sec-Purpose", "prefetch;prerender" ], [ "Purpose", "prefetch" ],
      [ "X-Moz", "prefetch" ], [ "X-Sec-Purpose", "prefetch" ] ].each { |name, value| visit "/projects", name => value }

    assert_empty Ahoy::Visit.all
  end

  test "bots only the list knows don't count, and with or without it browsers do" do
    bot = "#{CHROME} ExampleShot/1.0"
    visit "/projects", "User-Agent" => bot
    assert_equal 1, Ahoy::Visit.count

    with_bot_list do
      assert_no_difference(-> { Ahoy::Visit.count }) do
        [ bot, GOOGLEBOT, "", nil ].each { visit "/projects", "User-Agent" => it }
        assert_response :success
      end
      assert_difference(-> { Ahoy::Visit.count }) { visit "/projects" }
    end

    with_bot_list("[]") do
      assert_difference(-> { Ahoy::Visit.count }) { visit "/projects" }
      assert_response :success
    end
  end

  test "signed-in users don't count, previewing a template or not" do
    sign_in create_user(@site)
    draft = @site.templates.create!(name: "Draft", layout: "Draft")

    visit "/projects"
    assert_response :success
    visit "/projects?preview_template=#{draft.id}"
    assert_equal "Draft", response.body

    assert_empty Ahoy::Visit.all
  end

  test "each site has its own visits" do
    other = create_site(domain: "other.com")
    other.templates.create!(name: "Active", layout: "Other", active: true)
    create_exhibit(other, title: "Projects", published: true)

    visit "/projects"
    visit "http://other.com/projects", "Referer" => "http://example.com/projects"

    assert_equal [ nil ], @site.visits.pluck(:referrer)
    assert_equal [ "http://example.com/projects" ], other.visits.pluck(:referrer)
    assert_not_equal @site.visits.sole.visitor_token, other.visits.sole.visitor_token
  end

  test "a failure is reported and the page still shown" do
    failing = ->(*) { raise ActiveRecord::ConnectionNotEstablished, "gone" }

    error = assert_error_reported(ActiveRecord::ConnectionNotEstablished) do
      stub_visit_creation(failing) { visit "/projects" }
    end

    assert error.handled?
    assert_response :success
    assert_equal "<h1>Projects</h1>", response.body
  end

  test "takes one query" do
    visit "/projects"
    queries = capture_sql_of { visit "/projects" }.grep(/ahoy|users/i)

    assert_equal 1, queries.size, queries.join("\n")
  end

  private
    def visit(url, headers = {})
      get url, headers: { "User-Agent" => CHROME }.merge(headers)
    end

    def stub_visit_creation(replacement)
      Ahoy::Visit.define_singleton_method(:create!, replacement)
      yield
    ensure
      Ahoy::Visit.singleton_class.remove_method(:create!)
    end

    def capture_sql_of(&block)
      queries = []
      ActiveSupport::Notifications.subscribed(->(*, payload) { queries << payload[:sql] }, "sql.active_record", &block)
      queries
    end
end
