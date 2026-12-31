module Exposit
  module Core
    module Cloudflare
      # Behind Cloudflare the app is told the address of Cloudflare's server, for all visitors who come through it.
      # The visitor's own is in CF-Connecting-IP. This passes it on as X-Forwarded-For, for ActionDispatch::RemoteIp
      # to make it request.remote_ip.
      #
      # Anyone can send that header, so it only counts when the one who connected to our proxy is Cloudflare. That
      # is the last public address in X-Forwarded-For: kamal-proxy puts it there and drops what the visitor sent
      # (or, without its own SSL, adds it after that), and Thruster adds kamal-proxy's private one.
      class VisitorAddress
        ADDRESS = /\A[\h.:]{2,45}\z/ # no networks (/8) and zones (%eth0), which IPAddr takes as well

        def initialize(app)
          @app = app
        end

        def call(env)
          if env["HTTP_CF_CONNECTING_IP"] && (address = visitor_address(env))
            env["HTTP_X_FORWARDED_FOR"] = address
          end
          @app.call(env)
        end

        private
          def visitor_address(env)
            # Requests of Cloudflare Workers, which can make up the visitor's address.
            return if env["HTTP_CF_WORKER"]

            visitor = parse(env["HTTP_CF_CONNECTING_IP"])
            return if visitor.nil? || local?(visitor)

            server = connected_from(env)
            visitor.to_s if server && Cloudflare.include?(server)
          end

          # Nil if an address on the way isn't one: what is before it can't be relied on then.
          def connected_from(env)
            [ *env["HTTP_X_FORWARDED_FOR"].to_s.split(","), env["REMOTE_ADDR"].to_s ].reverse_each do |value|
              address = parse(value.strip)
              return address if address.nil? || !local?(address)
            end
            nil
          end

          # IPv4 addresses written as IPv6 (::ffff:192.0.2.1) as IPv4.
          def parse(value)
            IPAddr.new(value).native if value.match?(ADDRESS)
          rescue IPAddr::Error
            nil
          end

          def local?(address)
            address.private? || address.loopback? || address.link_local?
          end
      end
    end
  end
end
