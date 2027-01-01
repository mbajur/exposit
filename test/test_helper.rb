ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# Not the files downloaded in development.
CountryDatabase.directory = Rails.root.join("tmp/no-country-database")
Exposit::Core::Cloudflare.downloaded_list = Rails.root.join("tmp/no-cloudflare-ranges.txt")
BotList.file = Rails.root.join("tmp/no-bot-list.json")

# Records are built in tests rather than loaded from fixtures: nodes are a nested set
# (lft/rgt) with positions, which are awkward to keep consistent by hand.
module TestRecords
  def create_site(domain: "www.example.com", **attributes)
    Site.create!(domain: domain, title: "Test site", **attributes)
  end

  def create_user(site, email: "admin@example.com", password: "password123")
    site.users.create!(email: email, password: password)
  end

  def create_exhibit(site, title: "Exhibit", **attributes)
    Exhibit.create!(site: site, title: title, **attributes)
  end

  def create_link(site, title: "Link", url: "https://example.com", **attributes)
    Link.create!(site: site, title: title, url: url, **attributes)
  end

  def create_visit(site, date, visitor, path: "/", referrer: nil, country: nil)
    site.visits.create!(visited_on: date, visitor_token: visitor, path: path, referrer: referrer, country: country)
  end

  # The fixture has 203.0.113.0/24 in PL and 2001:db8::/32 in NO.
  def with_country_database(month: "2026-12")
    before = CountryDatabase.directory
    Dir.mktmpdir do |directory|
      CountryDatabase.directory = Pathname(directory)
      FileUtils.cp file_fixture("countries.mmdb"), "#{directory}/dbip-country-lite-#{month}.mmdb" if month
      yield CountryDatabase.directory
    end
  ensure
    CountryDatabase.directory = before
  end

  # The fixture's entries, and as many others as it takes for a list.
  def bot_list(*more)
    others = Array.new(BotList::COUNT.min) { { pattern: "other-bot-#{it};" } }
    (JSON.parse(file_fixture("bots.json").read) + others + more).to_json
  end

  def with_bot_list(content = bot_list)
    before = BotList.file
    Dir.mktmpdir do |directory|
      BotList.file = Pathname(directory).join("bots.json")
      BotList.file.binwrite(content) if content
      yield BotList.file
    end
  ensure
    BotList.file = before
    BotList.include?("") # forgets the patterns
  end

  def uploaded(name, content_type)
    Rack::Test::UploadedFile.new(file_fixture(name), content_type)
  end

  def create_media_block(node, file: "pixel.png", content_type: "image/png", **attributes)
    media = Media.new(site: node.site, **attributes)
    media.file.attach(io: file_fixture(file).open, filename: file, content_type: content_type)
    node.blocks.create!(blockable: media)
  end
end

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)

    include TestRecords
  end
end

class ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  CHROME = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36".freeze
  VISITS_SCRIPT = %r{<script src="/assets/exposit/front/visits-\h+\.js" type="module" data-turbo-eval="false"></script>}

  # What the template made of a public page, without the script that is added to all of them.
  def rendered_page
    response.body.sub(VISITS_SCRIPT, "")
  end

  # What ahoy.js sends for a page a browser shows.
  def view(page, referrer: nil, name: "$view", headers: {}, **options)
    event = { name:, properties: { page:, referrer: }.compact, time: Time.current.to_f, id: SecureRandom.uuid, js: true }
    send_events([ event ], headers: headers, **options)
  end

  def send_events(events, to: "/ahoy/events", headers: {})
    json = events.is_a?(String) ? events : events.to_json
    post to, params: { events_json: json }, headers: { "User-Agent" => CHROME, "Sec-Fetch-Site" => "same-origin" }.merge(headers)
  end
end
