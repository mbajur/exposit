require "test_helper"

class BotListTest < ActiveSupport::TestCase
  BOT = "Mozilla/5.0 (compatible; ExampleShot/1.0)".freeze
  CHROME = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36".freeze

  test "bots by the patterns, nobody without a file" do
    with_bot_list do
      assert_bots BOT, "#{CHROME} ExampleShot/1.0", "example-fetch/2.1", "Example 1.0 (+https://example.org)"
      assert_not_bots CHROME, "an example-fetch", "ExampleShot", "", nil
    end
    with_bot_list(nil) { assert_not_bots BOT, CHROME, "", nil }
  end

  test "ordinary browsers aren't bots" do
    assert_operator BotList::BROWSERS.size, :>=, 40
    with_bot_list { assert_not_bots(*BotList::BROWSERS) }
  end

  test "user agents that aren't text, or very long" do
    with_bot_list do
      assert_bots "\xFF\xC3 ExampleShot/1.0".b.freeze
      assert_bots "Zażółć ExampleShot/1.0".b
      assert_not_bots "\xFF\x00".b, "x" * 1.megabyte, "#{"x" * BotList::MAX_USER_AGENT_LENGTH}ExampleShot/1.0"
    end
  end

  test "entries that can't be used are skipped" do
    bad = [ nil, 1, "bare-text", [ "bare-array" ], {}, { pattern: nil }, { pattern: 5 }, { pattern: [ "in-array" ] }, { pattern: { a: "in-hash" } },
      { pattern: "" }, { pattern: "(unclosed" }, { pattern: "too-long#{"g" * BotList::MAX_PATTERN_LENGTH}" }, { pattern: "(slow)*\\1!" },
      { instances: [ "only-instance" ], url: "only-url" } ]

    with_bot_list(bot_list(*bad, { pattern: "the-last-one" })) do
      assert_no_error_reported { assert_bots BOT, "the-last-one" }
      assert_not_bots "bare-text", "bare-array", "in-array", "in-hash", "(unclosed", "5", "slowslow!", "only-instance", "only-url",
        "too-long#{"g" * BotList::MAX_PATTERN_LENGTH}"
    end
  end

  test "patterns that match an ordinary browser are left out, and only those" do
    too_much = [ "Mozilla", ".", "^", " ", "x*", "(?i)SAFARI", "Instagram", "FBAN|FB_IAB", "SamsungBrowser", "Chrome/[0-9]+", "iPhone" ]

    with_bot_list(bot_list(*too_much.map { { pattern: it } })) do
      assert_not_bots CHROME, *BotList::BROWSERS
      assert_bots BOT
    end
  end

  test "a pattern that takes too long means it's not a bot" do
    with_bot_list do
      assert_bots BOT
      slow = Regexp.new("(x*)*\\1$", timeout: 0.01)
      BotList.instance_variable_get(:@patterns).unshift(slow)
      assert_raises(Regexp::TimeoutError) { slow.match?("#{"x" * 400} ExampleShot/1.0") }

      assert_not_bots "#{"x" * 400} ExampleShot/1.0"
    end
  end

  test "another file is noticed without a restart, and read once" do
    with_bot_list do |file|
      assert_not_bots "new-bot"
      patterns = BotList.send(:patterns)
      assert_same patterns, BotList.send(:patterns)

      replace_file file, bot_list({ pattern: "new-bot" })
      assert_bots "new-bot", BOT

      file.delete
      assert_not_bots "new-bot", BOT
    end
  end

  test "a file that isn't a list is reported once, and the patterns from before stay" do
    broken = { "empty" => "", "no entries" => "[]", "an object" => "{}", "null" => "null", "a page" => "<html>", "cut off" => bot_list[0..-9],
      "too few" => JSON.parse(bot_list).first(BotList::COUNT.min - 1).to_json, "binary" => "\xFF\x00".b, "nested" => "[" * 5000,
      "too many" => Array.new(BotList::COUNT.max + 1) { { pattern: "other-bot-#{it};" } }.to_json }

    broken.each do |name, content|
      with_bot_list(content) do
        assert_error_reported(StandardError) { assert_not BotList.include?(BOT), name }
        assert_no_error_reported { assert_not BotList.include?(BOT), name }
      end
      with_bot_list do |file|
        assert_bots BOT
        replace_file file, content
        assert_error_reported(StandardError) { assert BotList.include?(BOT), name }
      end
    end
  end

  test "a file that can't be read is as good as none" do
    with_bot_list(nil) do |file|
      file.mkdir
      assert_error_reported(SystemCallError) { assert_not_bots BOT }
    end
  end

  test "a download is saved whole, once a day" do
    with_bot_list(nil) do |file|
      assert update(bot_list)
      assert_equal [ bot_list, [ file ] ], [ file.read, file.dirname.children ]
      assert_bots BOT

      travel 22.hours
      assert_not update(-> { flunk "downloaded again" })
      travel 1.hour + 1.minute
      assert update(bot_list({ pattern: "new-bot" }))
      assert_bots "new-bot"
    end
  end

  test "anything wrong with a download keeps the current file and is reported" do
    with_bot_list do |file|
      travel 1.day
      [ "", "[]", "<html>", bot_list[0..-9], Net::ReadTimeout.new, Timeout::Error.new, OpenSSL::SSL::SSLError.new, SocketError.new ].each do |answer|
        assert_error_reported(StandardError) { assert_not update(answer) }
        assert_equal [ bot_list, [ file ] ], [ file.read, file.dirname.children ]
      end
      assert_bots BOT
    end
  end

  test "a file that can't be written is reported" do
    with_bot_list(nil) do |file|
      BotList.file = file.dirname.join("missing/bots.json")
      assert_error_reported(Errno::ENOENT) { assert_not update(bot_list) }
    end
  end

  test "downloads take complete answers of a sensible size only" do
    assert_equal "[]", serve("HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\n[]")
    assert_equal [ "GET /list.json HTTP/1.1", "accept-encoding: identity", "accept: */*", "user-agent: ruby" ],
      [ @request.first, *@request.drop(1).map(&:downcase).grep_v(/\A(host|connection):/).sort ]

    large = BotList::MAX_DOWNLOAD + 1
    { "cut off" => "HTTP/1.1 200 OK\r\nContent-Length: 9\r\n\r\n[]",
      "large" => "HTTP/1.1 200 OK\r\nContent-Length: #{large}\r\n\r\n#{"1" * large}",
      "redirect" => "HTTP/1.1 302 Found\r\nLocation: http://example.org/\r\nContent-Length: 0\r\n\r\n",
      "failure" => "HTTP/1.1 503 Unavailable\r\nContent-Length: 0\r\n\r\n" }.each do |name, answer|
      assert_raises(EOFError, BotList::InvalidList, name) { serve(answer) }
    end
    assert BotList::SOURCE.start_with?("https://")
  end

  test "production runs it" do
    assert_includes Rails.application.config_for(:recurring, env: :production).values.pluck(:command), "BotList.update"
  end

  private
    def assert_bots(*user_agents)
      user_agents.each { assert BotList.include?(it), it.inspect.truncate(200) }
    end

    def assert_not_bots(*user_agents)
      user_agents.each { assert_not BotList.include?(it), it.inspect.truncate(200) }
    end

    # Another file under the same name, as an update makes it.
    def replace_file(file, content)
      file.sub_ext(".new").tap { it.binwrite(content) }.rename(file)
    end

    # Without the network: the download's text, an exception it raises or a block to call.
    def update(answer)
      original = BotList.method(:download)
      BotList.define_singleton_method(:download) do
        case answer
        when Exception then raise answer
        when Proc then answer.call
        else answer
        end
      end
      BotList.update
    ensure
      BotList.define_singleton_method(:download, original)
    end

    # One plain HTTP answer from this machine.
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
      BotList.send(:fetch, URI("http://127.0.0.1:#{server.local_address.ip_port}/list.json"))
    ensure
      thread.join(2)
      server.close
    end
end
