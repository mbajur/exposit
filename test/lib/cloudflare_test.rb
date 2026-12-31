require "test_helper"

class CloudflareTest < ActiveSupport::TestCase
  Cloudflare = Exposit::Core::Cloudflare

  V4 = %w[ 173.245.48.0/20 103.21.244.0/22 103.22.200.0/22 103.31.4.0/22 141.101.64.0/18 ].freeze
  V6 = %w[ 2400:cb00::/32 2606:4700::/32 2a06:98c0::/29 ].freeze

  setup do
    @directory = Pathname(Dir.mktmpdir)
    @before = Cloudflare.downloaded_list
    Cloudflare.downloaded_list = @directory.join("ranges.txt")
    Cloudflare.reset
  end

  teardown do
    Cloudflare.downloaded_list = @before
    Cloudflare.reset
    @directory.rmtree
  end

  test "the shipped list is used until there is a downloaded one" do
    assert_includes_addresses "188.114.96.11", "172.71.255.255", "2400:cb00::1", "2a06:98c7:ffff::1"
    assert_not_includes_addresses "188.114.95.255", "188.114.112.0", "172.72.0.0", "203.0.113.7", "2a06:98c8::", "::1", "::188.114.96.11"
  end

  test "a new list is noticed without a restart, the file being looked at once a minute" do
    assert_includes_addresses "188.114.96.11"
    write V4 + V6

    assert_includes_addresses "188.114.96.11"
    a_minute_later
    assert_not_includes_addresses "188.114.96.11"
    assert_includes_addresses "173.245.48.1"

    Cloudflare.downloaded_list.delete
    a_minute_later
    assert_includes_addresses "188.114.96.11"
  end

  test "a file that isn't a list is reported once, and the shipped one used" do
    write [ "0.0.0.0/0" ]

    assert_error_reported(Cloudflare::InvalidList) { assert_includes_addresses "188.114.96.11" }
    assert_no_error_reported do
      a_minute_later
      assert_not_includes_addresses "8.8.8.8"
    end
  end

  test "a download replaces the list, and is written only when it differs" do
    assert update(V4.join("\n"), V6.join("\n"))
    assert_equal (V4 + V6).join("\n") + "\n", Cloudflare.downloaded_list.read
    assert_equal [ Cloudflare.downloaded_list ], @directory.children

    written = Cloudflare.downloaded_list.stat
    assert_not update(V4.join("\n") + "\n", V6.join("\n"))
    assert_equal [ written.ino, written.mtime ], Cloudflare.downloaded_list.stat.then { [ it.ino, it.mtime ] }
  end

  test "anything wrong with either download keeps the current list and is reported" do
    write V4 + V6
    v4, v6 = V4.join("\n"), V6.join("\n")

    { "empty" => [ "", v6 ], "one missing" => [ v4, "" ], "swapped" => [ v6, v4 ], "too few" => [ V4.first(4).join("\n"), v6 ],
      "too many" => [ (0..100).map { "104.#{it}.0.0/16" }.join("\n"), v6 ], "a page" => [ "<html>", v6 ], "blank line" => [ V4.join("\n\n"), v6 ],
      "cut off" => [ v4.delete_suffix("/18"), v6 ], "everyone" => [ "#{v4}\n0.0.0.0/0", v6 ], "half of everyone" => [ "#{v4}\n128.0.0.0/1", v6 ],
      "too large" => [ "#{v4}\n8.0.0.0/8", v6 ], "all of IPv6" => [ v4, "#{v6}\n::/0" ], "private" => [ "#{v4}\n192.168.0.0/16", v6 ],
      "around a private one" => [ "#{v4}\n192.128.0.0/10", v6 ], "local IPv6" => [ v4, "#{v6}\nfd00::/32" ], "IPv4 as IPv6" => [ v4, "#{v6}\n::ffff:0:0/32" ],
      "not a network" => [ "#{v4}\n104.16.0.1/13", v6 ], "one address" => [ "#{v4}\n104.16.0.1/32", v6 ], "no address" => [ "#{v4}\n999.1.1.0/20", v6 ],
      "timeout" => [ v4, Net::ReadTimeout.new ], "certificate" => [ OpenSSL::SSL::SSLError.new, v6 ] }.each do |name, (first, second)|
      assert_error_reported(StandardError) { assert_not update(first, second), name }
      assert_equal (V4 + V6).join("\n") + "\n", Cloudflare.downloaded_list.read, name
      assert_equal 1, @directory.children.size, name
    end
  end

  test "a file that can't be written is reported" do
    Cloudflare.downloaded_list = @directory.join("missing/ranges.txt")

    assert_error_reported(Errno::ENOENT) { assert_not update(V4.join("\n"), V6.join("\n")) }
  end

  test "downloads take complete answers of a sensible size only" do
    body = V4.join("\n")

    assert_equal body, serve("HTTP/1.1 200 OK\r\nContent-Length: #{body.bytesize}\r\n\r\n#{body}")
    { "cut off" => "HTTP/1.1 200 OK\r\nContent-Length: #{body.bytesize + 9}\r\n\r\n#{body}",
      "large" => "HTTP/1.1 200 OK\r\nContent-Length: 20000\r\n\r\n#{"1" * 20_000}",
      "redirect" => "HTTP/1.1 302 Found\r\nLocation: http://example.org/\r\nContent-Length: 0\r\n\r\n",
      "failure" => "HTTP/1.1 503 Unavailable\r\nContent-Length: 0\r\n\r\n" }.each do |name, answer|
      assert_raises(EOFError, Cloudflare::InvalidList, name) { serve(answer) }
    end
  end

  test "requests say nothing about who asks" do
    serve "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"

    assert_equal [ "GET /ips-v4 HTTP/1.1", "accept-encoding: identity", "accept: */*", "user-agent: ruby" ],
      [ @request.first, *@request.drop(1).map(&:downcase).grep_v(/\Ahost:/).sort ]
  end

  test "both addresses are HTTPS with certificates checked" do
    connections = []
    replace(:fetch, ->(http, path) { connections << [ http.address, path, http.use_ssl?, http.verify_mode ]; "" }) { Cloudflare.update }

    assert_equal [ "www.cloudflare.com", "/ips-v4", true ], connections.first.first(3)
    assert_includes [ nil, OpenSSL::SSL::VERIFY_PEER ], connections.first.last
    assert Cloudflare::SOURCES.values.all? { it.start_with?("https://") }
  end

  test "production runs it" do
    assert_includes Rails.application.config_for(:recurring, env: :production).values.pluck(:command), "Exposit::Core::Cloudflare.update"
  end

  private
    def write(lines)
      Cloudflare.downloaded_list.write(lines.join("\n") + "\n")
    end

    def a_minute_later
      Cloudflare.instance_variable_set(:@checked_at, Cloudflare.instance_variable_get(:@checked_at) - 61)
    end

    def assert_includes_addresses(*addresses)
      addresses.each { assert Cloudflare.include?(IPAddr.new(it)), it }
    end

    def assert_not_includes_addresses(*addresses)
      addresses.each { assert_not Cloudflare.include?(IPAddr.new(it)), it }
    end

    def update(*answers)
      by_url = Cloudflare::SOURCES.values.zip(answers).to_h
      replace(:download, ->(url) { by_url[url].then { it.is_a?(Exception) ? raise(it) : it } }) { Cloudflare.update }
    end

    def replace(name, replacement)
      original = Cloudflare.method(name)
      Cloudflare.define_singleton_method(name, replacement)
      yield
    ensure
      Cloudflare.define_singleton_method(name, original)
    end

    # One plain HTTP answer from this machine, to what `download` would ask of Cloudflare.
    def serve(answer)
      server = TCPServer.new("127.0.0.1", 0)
      thread = Thread.new do
        client = server.accept
        @request = client.each_line(chomp: true).take_while(&:present?)
        client.write(answer)
      rescue Errno::EPIPE, Errno::ECONNRESET
      ensure
        client&.close
      end
      http = Net::HTTP.new("127.0.0.1", server.local_address.ip_port, nil)
      http.ignore_eof = false
      http.max_retries = 0
      Cloudflare.send(:fetch, http, "/ips-v4")
    ensure
      thread.join(2)
      server.close
    end
end
