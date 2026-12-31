require "net/http"

module Exposit
  module Core
    # The addresses Cloudflare's servers connect from, for telling who is behind them (Cloudflare::VisitorAddress).
    # In a text file, one range per line: the one downloaded last, or until then the one shipped here.
    module Cloudflare
      class InvalidList < StandardError; end

      SOURCES = { 4 => "https://www.cloudflare.com/ips-v4", 6 => "https://www.cloudflare.com/ips-v6" }.freeze
      SHIPPED_LIST = Pathname(__dir__).join("cloudflare/ranges.txt")

      # What a list has to look like: how many ranges, and how large by their prefix. There were 15 and 7 in 2026.
      COUNTS = { 4 => 5..100, 6 => 3..100 }.freeze
      PREFIXES = { 4 => 10..24, 6 => 20..48 }.freeze

      GLOBAL_IPV6 = IPAddr.new("2000::/3")
      RESERVED = %w[
        0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24 192.0.2.0/24
        192.168.0.0/16 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24 224.0.0.0/3 2001:db8::/32
      ].map { IPAddr.new(it) }.freeze

      MAX_DOWNLOAD = 16.kilobytes
      DOWNLOAD_TIMEOUT = 30.seconds
      CHECK_FILE_EVERY = 60 # seconds

      # In the storage volume, so it's still there after a deploy.
      mattr_accessor :downloaded_list, default: nil

      class << self
        # Whether an IPAddr is one of Cloudflare's.
        def include?(ip)
          address = ip.to_i
          ranges[ip.ipv4? ? 4 : 6].any? { it.cover?(address) }
        end

        # Downloads the list. Whatever goes wrong, the current one stays. Run daily (config/recurring.yml).
        def update
          lists = SOURCES.map do |family, url|
            download(url).tap { |text| raise InvalidList, "#{url} has other addresses too" if parse(text)[10 - family].any? }
          end
          save(lists.map { |text| "#{text.strip}\n" }.join)
        rescue StandardError => error
          Rails.error.report(error, handled: true)
          false
        end

        # Looks at the file again on the next request.
        def reset
          @ranges = @checked_at = @file_version = nil
        end

        private
          # In memory. The file is looked at once a minute, and read only when it's another one, so all
          # processes notice a new list by themselves.
          def ranges
            now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
            if @ranges.nil? || now - @checked_at > CHECK_FILE_EVERY
              @checked_at = now
              version = file_version
              @ranges = read_ranges(version) if @ranges.nil? || version != @file_version
              @file_version = version
            end
            @ranges
          end

          def file_version
            downloaded_list&.stat&.then { [ it.mtime, it.size, it.ino ] }
          rescue SystemCallError
            nil
          end

          def read_ranges(version)
            version ? validated(downloaded_list.read) : validated(SHIPPED_LIST.read)
          rescue InvalidList, SystemCallError => error
            Rails.error.report(error, handled: true)
            validated(SHIPPED_LIST.read)
          end

          # The first and last address of each range as numbers, by family.
          def validated(text)
            parse(text).each do |family, ranges|
              raise InvalidList, "#{ranges.size} IPv#{family} ranges" unless COUNTS[family].cover?(ranges.size)
            end
          end

          def parse(text)
            { 4 => [], 6 => [] }.tap do |ranges|
              text.strip.each_line(chomp: true) do |line|
                network = parse_range(line)
                ranges[network.ipv4? ? 4 : 6] << (network.to_range.begin.to_i..network.to_range.end.to_i)
              end
            end
          end

          def parse_range(line)
            address, prefix = line.match(%r{\A([\h.:]{2,39})/(\d{1,3})\z})&.captures
            raise InvalidList, "not a range: #{line.truncate(60).inspect}" unless address

            network = IPAddr.new(line)
            valid = PREFIXES[network.ipv4? ? 4 : 6].cover?(prefix.to_i) && network == IPAddr.new(address) && public?(network)
            valid ? network : raise(InvalidList, "not a range Cloudflare would have: #{line}")
          rescue IPAddr::Error
            raise InvalidList, "not a range: #{line}"
          end

          def public?(network)
            return false if network.ipv6? && !GLOBAL_IPV6.include?(network)

            RESERVED.none? { it.family == network.family && (it.include?(network) || network.include?(it)) }
          end

          def save(text)
            validated(text)
            return false if downloaded_list.exist? && downloaded_list.read == text

            # Under its name only once it's whole.
            part = downloaded_list.sub_ext(".part")
            part.open("w") { |file| file.write(text); file.fsync }
            part.rename(downloaded_list)
            true
          end

          def download(url)
            uri = URI(url)
            http = Net::HTTP.new(uri.host, uri.port)
            http.use_ssl = true # certificates are checked by default
            http.open_timeout = http.read_timeout = 5
            http.max_retries = 0
            http.ignore_eof = false # or a list cut off halfway would look complete
            Timeout.timeout(DOWNLOAD_TIMEOUT) { fetch(http, uri.path) }
          end

          def fetch(http, path)
            http.start do
              # Net::HTTP would say only "Ruby" as well, this is to keep it so.
              http.request_get(path, "User-Agent" => "Ruby", "Accept-Encoding" => "identity") { |response| return read(response) }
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
  end
end
