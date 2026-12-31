require "net/http"

# Tells the country of an address from a file on this server, so no address is sent anywhere: DB-IP's free
# IP to Country Lite. Its licence (CC BY 4.0) asks for a link to db-ip.com where the countries are shown.
module CountryDatabase
  SOURCE = "https://download.db-ip.com/free/%s.gz".freeze

  # Kept in the storage volume, so it's still there after a deploy.
  mattr_accessor :directory, default: Rails.root.join("storage")

  class << self
    # Two letters, such as PL. Nil when it isn't known, also while there is no file yet.
    def country(ip)
      code = reader&.get(ip)&.dig("country", "iso_code")
      code if code&.match?(/\A[A-Z]{2}\z/) && code != "ZZ"
    end

    # Downloads this month's file once it's out, and until then keeps the last one. Run hourly
    # (config/recurring.yml), so that a new server doesn't wait for it long.
    def update
      this_month = file_name(Date.current)
      return if directory.join(this_month).exist?

      download(this_month) || (download(file_name(Date.current.prev_month)) unless current_file)
    end

    private
      def file_name(date)
        "dbip-country-lite-#{date.strftime("%Y-%m")}.mmdb"
      end

      def files
        directory.glob("dbip-country-lite-*.mmdb").sort
      end

      def current_file
        files.last
      end

      # In memory, some 8 MB, and read again when there is a newer file.
      def reader
        file = current_file
        @reader = (MaxMind::DB.new(file.to_s, mode: MaxMind::DB::MODE_MEMORY) if file) if file != @reader_file
        @reader_file = file
        @reader
      end

      # False if there is no such file (yet).
      def download(name)
        response = fetch(URI(format(SOURCE, name)))
        return false if response.is_a?(Net::HTTPNotFound)

        response.value # raises unless successful
        save(name, Zlib.gunzip(response.body))
      end

      def fetch(uri)
        Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 60) { it.get(uri.path) }
      end

      # Under its name only once it's whole and known to be readable.
      def save(name, content)
        MaxMind::DB.new(content, mode: MaxMind::DB::MODE_PARAM_IS_BUFFER)
        outdated = files
        part = directory.join("#{name}.part")
        part.binwrite(content)
        part.rename(directory.join(name))
        outdated.each(&:delete)
        true
      end
  end
end
