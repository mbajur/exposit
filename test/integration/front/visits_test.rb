require "test_helper"

class FrontVisitsTest < ActionDispatch::IntegrationTest
  GOOGLEBOT = "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)".freeze

  setup do
    @site = create_site(domain: "example.com")
    @template = @site.templates.create!(name: "Active", layout: "<h1>{{ page.title }}</h1>", active: true)
    @page = create_exhibit(@site, title: "Projects", published: true)
    host! "example.com"
  end

  test "stores the site, day, page, referrer and a token, and nothing else" do
    travel_to Time.utc(2026, 12, 31, 23, 59) do
      view "/projects", referrer: "https://news.example.org/a/b?user=1#top"
    end

    assert_response :success
    recorded = Ahoy::Visit.sole
    assert_equal %w[ country id path referrer site_id visited_on visitor_token ], Ahoy::Visit.column_names.sort
    assert_equal [ @site, Date.new(2026, 12, 31), "/projects", "https://news.example.org/a/b" ],
      [ recorded.site, recorded.visited_on, recorded.path, recorded.referrer ]
    assert_match(/\A\h{64}\z/, recorded.visitor_token)
  end

  test "the page and the referrer are those of the event, not of the request" do
    view "/projects", headers: { "Referer" => "https://elsewhere.example/x" }

    assert_equal [ [ "/projects", nil ] ], Ahoy::Visit.pluck(:path, :referrer)
  end

  test "the home page and other forms of an address are the same page" do
    @page.update!(home: true)

    [ "/", "//", "/projects/", "//projects", "/projects" ].each { view it }

    assert_equal %w[ / /projects ], Ahoy::Visit.order(:id).pluck(:path)
  end

  test "sets no cookies, also for visitors who have old ones of Ahoy's" do
    cookies["ahoy_visitor"] = cookies["ahoy_visit"] = "old"

    [ -> { get "/projects" }, -> { view "/projects" }, -> { view "/missing" }, -> { post "/ahoy/visits" } ].each do |request|
      request.call
      assert_nil response.headers["Set-Cookie"]
    end
    assert_equal 1, Ahoy::Visit.count
  end

  test "a visitor's pages count each, and the visitor is one all month" do
    create_exhibit(@site, title: "Info", published: true)

    view "/projects", headers: { "REMOTE_ADDR" => "203.0.113.7" }
    view "/info", headers: { "REMOTE_ADDR" => "203.0.113.7" }
    view "/projects", headers: { "REMOTE_ADDR" => "198.51.100.7" }

    assert_equal %w[ /projects /info /projects ], Ahoy::Visit.order(:id).pluck(:path)
    assert_equal 2, Ahoy::Visit.distinct.count(:visitor_token)
  end

  test "a page counts again half an hour after it was counted, refreshed meanwhile or not" do
    travel_to Time.utc(2026, 12, 15, 12)
    view "/projects"
    [ 1.second, 10.minutes, 19.minutes + 58.seconds ].each do |time|
      travel time
      view "/projects", referrer: "https://example.org/"
      assert_response :success
      assert_nil Ahoy::Visit.sole.referrer
    end

    travel 1.second
    view "/projects", referrer: "https://example.org/"
    assert_equal [ nil, "https://example.org/" ], Ahoy::Visit.order(:id).pluck(:referrer)

    travel 29.minutes
    view "/projects"
    assert_equal 2, Ahoy::Visit.count
  end

  test "a view that couldn't be saved counts the next time" do
    Ahoy::Visit.define_singleton_method(:create!) { |*| raise ActiveRecord::ConnectionNotEstablished, "gone" }
    assert_raises(ActiveRecord::ConnectionNotEstablished) { view "/projects" } # Ahoy reports it in production
    Ahoy::Visit.singleton_class.remove_method(:create!)
    view "/projects"

    assert_equal 1, Ahoy::Visit.count
  end

  test "the country is that of the visitor's address, behind Cloudflare or not, and no header's" do
    with_country_database do
      view "/projects", headers: { "X-Forwarded-For" => "203.0.113.7", "CF-IPCountry" => "DE" }
      view "/projects", headers: { "X-Forwarded-For" => "188.114.96.11", "CF-Connecting-IP" => "2001:db8::7" }
      view "/projects", headers: { "X-Forwarded-For" => "198.51.100.7" }
    end
    view "/projects", headers: { "X-Forwarded-For" => "203.0.113.7", "User-Agent" => "#{CHROME} Other" }

    assert_equal [ "PL", "NO", nil, nil ], Ahoy::Visit.order(:id).pluck(:country)
  end

  test "a request can't choose its visitor token" do
    @page.update!(home: true)
    view "/", headers: { "Ahoy-Visitor" => "chosen", "Ahoy-Visit" => "chosen" }
    post "/ahoy/events", params: { events_json: [ { name: "$view", properties: { page: "/projects" } } ].to_json, visit_token: "chosen", visitor_token: "chosen" },
      headers: { "User-Agent" => CHROME, "Sec-Fetch-Site" => "same-origin" }

    assert_equal 2, Ahoy::Visit.count
    assert_equal 1, Ahoy::Visit.distinct.count(:visitor_token)
    assert_match(/\A\h{64}\z/, Ahoy::Visit.first.visitor_token)
  end

  test "only existing pages count" do
    create_exhibit(create_site(domain: "other.com"), title: "Theirs", published: true)

    [ "/", "/missing", "/theirs", "/admin", "/up", "https://example.com/projects", "/projects?a=1", "/projects\n", "/projects\0", "/%FF",
      "/\xFF", "/#{"a" * 6000}", "", nil, 1, [ "/projects" ], { a: "/projects" } ].each do |page|
      # JSON can't have \xFF, but requests can.
      properties = page.to_s.valid_encoding? ? { page: page }.to_json : %({"page":"/\xFF"})
      send_events %([{"name":"$view","properties":#{properties}}])

      assert_includes [ 200, 400 ], response.status, page.inspect
      assert_empty Ahoy::Visit.all, page.inspect
    end
  end

  test "anything else sent is left alone" do
    view "/projects", name: "$click"
    send_events [ { name: "$view", properties: "/projects" } ]
    send_events [ { name: "$view" } ]
    send_events [ {} ]
    assert_response :success

    [ "{", "1", "[1]", "{}" ].each { send_events it }
    post "/ahoy/visits", params: { landing_page: "http://example.com/projects", visit_token: "a", visitor_token: "b" }, headers: { "User-Agent" => CHROME }
    assert_response :success
    view "/projects", referrer: "https://example.org/#{"a" * 9000}"
    assert_response :content_too_large

    assert_empty Ahoy::Visit.all
  end

  test "a request counts once, with a referrer that is a website's" do
    event = { name: "$view", properties: { page: "/projects", referrer: { a: 1 } } }
    send_events [ event ] * 10

    assert_nil Ahoy::Visit.sole.referrer
  end

  test "only the website's own pages can send views" do
    [ { "Sec-Fetch-Site" => "cross-site", "Origin" => "https://evil.example" }, { "Sec-Fetch-Site" => "same-site", "Origin" => "http://www.example.com" },
      { "Sec-Fetch-Site" => nil, "Origin" => "null" }, { "Sec-Fetch-Site" => nil, "Origin" => nil } ].each do |headers|
      view "/projects", headers: headers
      assert_empty Ahoy::Visit.all, headers.inspect
    end

    view "/projects", headers: { "Sec-Fetch-Site" => nil, "Origin" => "http://example.com" }
    view "/projects", headers: { "Origin" => "null", "REMOTE_ADDR" => "203.0.113.7" } # with a no-referrer policy
    assert_equal 2, Ahoy::Visit.count
  end

  test "hosts of no website, and private websites, have no visits" do
    view "/projects", to: "http://unknown.example/ahoy/events"
    @site.update!(private_site: true)
    view "/projects"

    assert_empty Ahoy::Visit.all
  end

  test "bots don't count" do
    [ GOOGLEBOT, "curl/8.7.1", "", nil ].each { view "/projects", headers: { "User-Agent" => it } }

    assert_empty Ahoy::Visit.all
  end

  test "bots only the list knows don't count, and with or without it browsers do" do
    bot = "#{CHROME} ExampleShot/1.0"
    view "/projects", headers: { "User-Agent" => bot }
    assert_equal 1, Ahoy::Visit.count

    with_bot_list do
      assert_no_difference(-> { Ahoy::Visit.count }) do
        [ bot, GOOGLEBOT, "", nil ].each { view "/projects", headers: { "User-Agent" => it } }
      end
      assert_difference(-> { Ahoy::Visit.count }) { view "/projects" }
    end

    with_bot_list("[]") do
      assert_difference(-> { Ahoy::Visit.count }) { view "/projects", headers: { "REMOTE_ADDR" => "203.0.113.7" } }
    end
  end

  # As in production, where a request without a token could lose its session.
  test "signed-in users don't count, and stay signed in" do
    with_forgery_protection do
      sign_in create_user(@site)
      view "/projects"
      assert_response :success
      assert_empty Ahoy::Visit.all

      get exposit_admin.stats_path
      assert_response :success

      sign_out :user
      view "/projects"
      assert_equal 1, Ahoy::Visit.count
    end
  end

  test "each site has its own visits" do
    other = create_site(domain: "other.com")
    create_exhibit(other, title: "Projects", published: true)

    view "/projects", referrer: "http://www.example.com/"
    view "/projects", to: "http://other.com/ahoy/events", referrer: "http://example.com/projects"

    assert_equal [ nil ], @site.visits.pluck(:referrer)
    assert_equal [ "http://example.com/projects" ], other.visits.pluck(:referrer)
    assert_not_equal @site.visits.sole.visitor_token, other.visits.sole.visitor_token
  end

  test "opening a page doesn't count by itself, and can't fail over it" do
    get "/projects", headers: { "User-Agent" => CHROME }

    assert_response :success
    assert_empty Ahoy::Visit.all
  end

  test "every public page has the script, whatever its template" do
    { "<html><body>x</body></html>\n" => "<html><body>x|</body></html>\n",
      "<html><BODY>x</BODY >" => "<html><BODY>x|</BODY >",
      "<html>x</html>" => "<html>x</html>|",
      "x" => "x|",
      "" => "|",
      "<body>x</body><!-- </body> -->" => "<body>x</body><!-- </body> -->|",
      "<body><script>'</body>'</script>x</body>" => "<body><script>'</body>'</script>x|</body>" }.each do |layout, expected|
      @template.update!(layout: layout)
      get "/projects"

      assert_equal expected, response.body.sub(VISITS_SCRIPT, "|"), layout
      assert_nil response.headers["Link"], "a preload would break import maps of templates"
    end
  end

  test "the scripts are served from here" do
    get "/projects"
    get css_select("script").sole["src"]
    assert_response :success
    assert_equal "text/javascript", response.media_type

    get response.body[%r{^import "(/assets/ahoy-\h+\.js)"$}, 1]
    assert_response :success
    assert_includes response.body, "Ahoy.js"
  end

  test "pages that aren't the website's don't have the script" do
    get exposit_admin.new_user_session_path
    assert_response :success
    assert_no_match %r{front/visits|/ahoy-}, response.body

    sign_in create_user(@site)
    get exposit_admin.stats_path
    assert_response :success
    assert_no_match %r{front/visits|/ahoy-}, response.body

    @site.update!(private_site: true)
    sign_out :user
    get "/projects"
    assert_response :service_unavailable
    assert_no_match %r{front/visits|/ahoy-}, response.body
  end

  private
    def with_forgery_protection
      ActionController::Base.allow_forgery_protection = true
      yield
    ensure
      ActionController::Base.allow_forgery_protection = false
    end
end
