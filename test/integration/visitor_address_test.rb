require "test_helper"

# What reaches the app in production: kamal-proxy with its own SSL replaces X-Forwarded-For by the address that
# connected to it, and Thruster, on the same machine, adds kamal-proxy's.
class VisitorAddressTest < ActionDispatch::IntegrationTest
  CHROME = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36".freeze
  PROXY = "172.18.0.2".freeze
  CLOUDFLARE = "188.114.96.11".freeze
  VISITOR = "203.0.113.7".freeze

  setup do
    @site = create_site(domain: "example.com")
    @site.templates.create!(name: "Active", layout: "{{ page.title }}", active: true)
    create_exhibit(@site, title: "Projects", published: true)
    host! "example.com"
  end

  test "through Cloudflare it's the visitor's own" do
    assert_address VISITOR, from: CLOUDFLARE, claimed: VISITOR
    assert_address "2001:db8:1::7", from: CLOUDFLARE, claimed: "2001:db8:1::7"
    assert_address "2001:db8:1::7", from: "2400:cb00::1", claimed: "2001:DB8:1:0::7"
    assert_address VISITOR, from: "::ffff:#{CLOUDFLARE}", claimed: "::ffff:#{VISITOR}"
  end

  test "also when kamal-proxy passes on what was sent, and when nothing adds its own address" do
    assert_address VISITOR, forwarded: "1.2.3.4, #{VISITOR}, #{CLOUDFLARE}, #{PROXY}", claimed: VISITOR
    assert_address VISITOR, forwarded: CLOUDFLARE, claimed: VISITOR
    assert_address VISITOR, forwarded: nil, remote: CLOUDFLARE, claimed: VISITOR
  end

  test "straight to the server nobody can choose one" do
    assert_address VISITOR, from: VISITOR, claimed: "198.51.100.1"
    assert_address VISITOR, from: VISITOR, claimed: CLOUDFLARE
    assert_address "2001:db8:1::7", from: "2001:db8:1::7", claimed: "198.51.100.1"
    assert_address VISITOR, forwarded: "#{CLOUDFLARE}, #{VISITOR}, #{PROXY}", claimed: "198.51.100.1"
    assert_address VISITOR, forwarded: "198.51.100.1, #{CLOUDFLARE}, #{VISITOR}, #{PROXY}"
  end

  test "an address of Cloudflare's before one that isn't valid doesn't count" do
    assert_address CLOUDFLARE, forwarded: "#{CLOUDFLARE}, x, #{PROXY}", claimed: VISITOR
    assert_address "127.0.0.1", forwarded: nil, claimed: VISITOR
  end

  test "Workers can't choose one either" do
    assert_address CLOUDFLARE, from: CLOUDFLARE, claimed: VISITOR, "CF-Worker" => "example.org"
  end

  test "without a valid one it stays that of Cloudflare's server" do
    [ nil, "", " ", "x", "1.2.3", "1.2.3.4.5", "999.1.1.1", "0/0", "1.2.3.4/8", "#{VISITOR}, 1.2.3.4", "fe80::1%eth0", "::ffff:10.0.0.1",
      "10.0.0.1", "127.0.0.1", "::1", "1" * 5000, "\xFF".b ].each do |claimed|
      assert_address CLOUDFLARE, from: CLOUDFLARE, claimed: claimed
    end
  end

  test "visitors are counted by it" do
    [ [ CLOUDFLARE, VISITOR ], [ "172.68.1.1", VISITOR ], [ CLOUDFLARE, "198.51.100.7" ], [ VISITOR, "198.51.100.7" ] ].each do |from, claimed|
      get "/projects", headers: { "User-Agent" => CHROME, **headers_for(from:, claimed:) }
    end

    first, through_another, someone_else, directly = Ahoy::Visit.order(:id).pluck(:visitor_token)
    assert_equal [ first, first ], [ through_another, directly ]
    assert_not_equal first, someone_else
  end

  test "sign-in attempts are limited by it" do
    with_rate_limits do
      10.times { assert_equal :attempted, attempt(from: CLOUDFLARE, claimed: VISITOR) }
      assert_equal :limited, attempt(from: "172.68.1.1", claimed: VISITOR)
      assert_equal :attempted, attempt(from: CLOUDFLARE, claimed: "198.51.100.7")

      10.times { assert_equal :attempted, attempt(from: "192.0.2.9", claimed: "198.51.100.#{100 + it}") }
      assert_equal :limited, attempt(from: "192.0.2.9", claimed: "198.51.100.200")
    end
  end

  private
    def headers_for(from: nil, claimed: nil, forwarded: "#{from}, #{PROXY}", remote: "127.0.0.1", **others)
      { "X-Forwarded-For" => forwarded, "CF-Connecting-IP" => claimed, "REMOTE_ADDR" => remote, **others }.compact
    end

    def assert_address(expected, **options)
      get "/projects", headers: headers_for(**options)

      assert_response :success
      assert_equal expected, request.remote_ip, options.inspect
    end

    def attempt(**options)
      post exposit_admin.user_session_path, headers: headers_for(**options), params: { user: { email: "x@example.com", password: "wrong" } }
      response.redirect? ? :limited : :attempted
    end

    # The test environment's cache keeps nothing, so nothing is limited.
    def with_rate_limits
      counts = ActiveSupport::Cache::MemoryStore.new
      store = Exposit::Admin::SessionsController.cache_store
      store.define_singleton_method(:increment) { |*args, **options| counts.increment(*args, **options) }
      yield
    ensure
      store.singleton_class.remove_method(:increment)
    end
end
