require "test_helper"

class CountryDatabaseTest < ActiveSupport::TestCase
  setup do
    travel_to Time.utc(2027, 1, 1, 12)
    @requested = []
  end

  test "countries by address, nil when unknown or without a file" do
    with_country_database do
      assert_equal %w[ PL NO ], [ CountryDatabase.country("203.0.113.200"), CountryDatabase.country("2001:db8::1") ]
      assert_nil CountryDatabase.country("127.0.0.1")
      assert_nil CountryDatabase.country("::1")
    end
    assert_nil CountryDatabase.country("203.0.113.200")
  end

  test "a new month's file replaces the last one, and is downloaded once" do
    with_country_database do |directory|
      assert_equal "PL", CountryDatabase.country("203.0.113.1")
      2.times { update "2027-01" => found }

      assert_equal %w[ dbip-country-lite-2027-01.mmdb ], directory.children.map { it.basename.to_s }
      assert_equal %w[ 2027-01 ], @requested
      assert_equal "PL", CountryDatabase.country("203.0.113.1")
    end
  end

  test "until it's out the last one stays, and a new server gets that" do
    with_country_database do |directory|
      update({})
      assert_equal %w[ 2027-01 ], @requested
      assert_equal 1, directory.children.size
    end

    with_country_database(month: nil) do
      update "2026-12" => found
      assert_equal %w[ 2027-01 2027-01 2026-12 ], @requested
      assert_equal "PL", CountryDatabase.country("203.0.113.1")
    end
  end

  test "a failed or broken download changes nothing" do
    with_country_database do |directory|
      assert_raises(Net::HTTPFatalError) { update "2027-01" => response(Net::HTTPServiceUnavailable, 503, "") }
      assert_raises(Zlib::Error) { update "2027-01" => response(Net::HTTPOK, 200, "<html>") }
      assert_raises(MaxMind::DB::InvalidDatabaseError) { update "2027-01" => response(Net::HTTPOK, 200, Zlib.gzip("cut off")) }

      assert_equal %w[ dbip-country-lite-2026-12.mmdb ], directory.children.map { it.basename.to_s }
    end
  end

  test "production runs it" do
    assert_includes Rails.application.config_for(:recurring, env: :production).values.pluck(:command), "CountryDatabase.update"
  end

  private
    # Without the network: `responses` by month, anything else is a 404.
    def update(responses)
      requested = @requested
      original = CountryDatabase.method(:fetch)
      not_found = response(Net::HTTPNotFound, 404, "")
      CountryDatabase.define_singleton_method(:fetch) do |uri|
        requested << uri.path[/\d{4}-\d\d/]
        responses.fetch(requested.last, not_found)
      end
      CountryDatabase.update
    ensure
      CountryDatabase.define_singleton_method(:fetch, original)
    end

    def found
      response(Net::HTTPOK, 200, Zlib.gzip(file_fixture("countries.mmdb").binread))
    end

    def response(type, code, body)
      type.new("1.1", code.to_s, "").tap do |response|
        response.instance_variable_set(:@read, true)
        response.body = body
      end
    end
end
