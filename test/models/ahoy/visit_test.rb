require "test_helper"

class Ahoy::VisitTest < ActiveSupport::TestCase
  setup do
    @site = create_site(domain: "example.com")
  end

  test "the token is a visitor's for one site and one calendar month" do
    assert_equal token, token(date: Date.new(2026, 12, 31))
    assert_equal token, token(ip: "203.0.113.250"), "only the network's part of the address is used"

    assert_not_equal token, token(date: Date.new(2027, 1, 1))
    assert_not_equal token, token(date: Date.new(2025, 12, 1))
    assert_not_equal token, token(site: create_site(domain: "other.com"))
    assert_not_equal token, token(ip: "203.0.114.7")
    assert_not_equal token, token(user_agent: "Other")
    assert token(user_agent: nil, ip: "2001:db8::1")
  end

  test "the token depends on the server's secret" do
    plain = [ @site.id, "2026-12", "203.0.113.0", "Browser" ].join("/")

    assert_not_equal Digest::SHA256.hexdigest(plain), token
  end

  test "referrers are other websites' addresses without query, fragment and credentials" do
    { "https://Example.org/a/b?q=1#x" => "https://example.org/a/b",
      "http://example.org" => "http://example.org/",
      "http://example.org:8080/a" => "http://example.org:8080/a",
      "https://user:secret@example.org/a" => "https://example.org/a",
      "https://blog.example.com/a" => "https://blog.example.com/a",
      "https://example.org/#{"a" * 600}?b" => "https://example.org/" }.each do |url, stored|
      assert_equal stored, Ahoy::Visit.external_referrer(url, site: @site), url
    end
  end

  test "the site itself and anything that isn't a website are no referrers" do
    [ nil, "", "https://example.com/a", "http://www.example.com:3000/", "https://EXAMPLE.com./a", "about:blank", "/projects",
      "javascript:alert(1)", "data:text/html,x", "android-app://com.example/", "https://", "https://a b/", "http://exa\0mple.org/",
      "https://#{"a" * 600}.org/" ].each do |url|
      assert_nil Ahoy::Visit.external_referrer(url, site: @site), url.inspect
    end
  end

  private
    def token(site: @site, date: Date.new(2026, 12, 1), ip: "203.0.113.7", user_agent: "Browser")
      Ahoy::Visit.visitor_token(site:, date:, ip:, user_agent:)
    end
end
