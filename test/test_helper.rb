ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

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
end
