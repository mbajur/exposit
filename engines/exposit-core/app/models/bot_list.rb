require "net/http"

# Tells bots by their user agent from a list others keep: https://github.com/monperrus/crawler-user-agents.
# A second check, after Ahoy's own (config/initializers/ahoy.rb), so without a list only that one runs.
#
# Of the list only the patterns are used, and it isn't trusted: one that could take long or would match an
# ordinary browser (bot_list/browsers.txt) is left out. The others still count then, as it would take a
# change to the list, by someone else, to make a file without it. With many left out COUNT rejects the file.
module BotList
  class InvalidList < StandardError; end

  SOURCE = "https://raw.githubusercontent.com/monperrus/crawler-user-agents/master/crawler-user-agents.json".freeze
  MAX_DOWNLOAD = 5.megabytes # it had 0.5 in 2027
  DOWNLOAD_TIMEOUT = 60.seconds
  DOWNLOAD_EVERY = 23.hours # a bit less than a day, for the hourly job not to miss it by a second

  COUNT = 1_000..10_000 # patterns in a list, of which there were 1539 in 2027
  MAX_PATTERN_LENGTH = 200
  MAX_USER_AGENT_LENGTH = 500
  MATCH_TIMEOUT = 0.05 # seconds

  BROWSERS = Pathname(__dir__).join("bot_list/browsers.txt").readlines(chomp: true).freeze

  # In the storage volume, so it's still there after a deploy.
  mattr_accessor :file, default: Rails.root.join("storage/crawler-user-agents.json")

  class << self
    # One pattern after the other is some seven times faster than all of them in one.
    def include?(user_agent)
      text = user_agent.to_s.byteslice(0, MAX_USER_AGENT_LENGTH).force_encoding(Encoding::UTF_8).scrub
      patterns.any? { it.match?(text) }
    rescue Regexp::TimeoutError
      false
    end

    # Downloads the list once a day. Run hourly (config/recurring.yml), so that a new server doesn't wait for it
    # long and a failed download is tried again. Whatever goes wrong, the current list stays.
    def update
      return false if file.exist? && file.mtime > DOWNLOAD_EVERY.ago

      save(download)
      true
    rescue StandardError => error
      Rails.error.report(error, handled: true)
      false
    end

    private
      # In memory, and read again when there is another file, so all processes notice a new one by themselves.
      def patterns
        version = file_version
        read_file(version) if version != @version
        @patterns || []
      end

      def file_version
        file.stat.then { [ it.mtime, it.size, it.ino ] }
      rescue SystemCallError
        nil
      end

      # Keeps the patterns there are if the file can't be used, and doesn't try the same one again.
      def read_file(version)
        @patterns = version ? parse(file.binread) : []
      rescue StandardError => error
        Rails.error.report(error, handled: true)
      ensure
        @version = version
      end

      def parse(text)
        entries = JSON.parse(text)
        raise InvalidList, "not an array" unless entries.is_a?(Array)

        patterns = entries.filter_map { usable_pattern(it["pattern"]) if it.is_a?(Hash) }
        raise InvalidList, "#{patterns.size} usable patterns" unless COUNT.cover?(patterns.size)

        patterns
      end

      # Nil unless it's a regular expression that is quick for any text and matches no ordinary browser.
      def usable_pattern(source)
        return unless source.is_a?(String) && source.length.between?(1, MAX_PATTERN_LENGTH) && Regexp.linear_time?(source)

        pattern = Regexp.new(source, timeout: MATCH_TIMEOUT)
        pattern if BROWSERS.none? { pattern.match?(it) }
      rescue RegexpError # a timeout is one, too
        nil
      end

      # Under its name only once it's whole and known to be usable.
      def save(text)
        parse(text)
        part = file.sub_ext(".part")
        part.open("wb") { |io| io.write(text); io.fsync }
        part.rename(file)
      end

      def download
        Timeout.timeout(DOWNLOAD_TIMEOUT) { fetch(URI(SOURCE)) }
      end

      def fetch(uri)
        # Without ignore_eof: false a file cut off halfway would look complete.
        options = { use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 10, max_retries: 0, ignore_eof: false }
        Net::HTTP.start(uri.host, uri.port, options) do |http|
          http.request_get(uri.path, "User-Agent" => "Ruby", "Accept-Encoding" => "identity") { |response| return read(response) }
        end
      end

      def read(response)
        raise InvalidList, "HTTP #{response.code}" unless response.is_a?(Net::HTTPOK)

        body = +""
        response.read_body do |chunk|
          body << chunk
          raise InvalidList, "more than #{MAX_DOWNLOAD} bytes" if body.bytesize > MAX_DOWNLOAD
        end
        body
      end
  end
end
