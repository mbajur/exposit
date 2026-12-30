require "test_helper"
require Exposit::Core::Engine.root.join("db/migrate/20261230120000_add_redirect_to_www_to_sites")

class AddRedirectToWwwToSitesTest < ActiveSupport::TestCase
  # MIGRATION_TEST_DATABASE_URL runs it on another database, such as an empty PostgreSQL one.
  class Database < ActiveRecord::Base
    self.abstract_class = true
  end

  setup do
    Database.establish_connection(ENV["MIGRATION_TEST_DATABASE_URL"] || { adapter: "sqlite3", database: ":memory:" })
    connection.create_table(:sites, force: true) do |t|
      t.string :domain, null: false, index: { unique: true }
    end
  end

  teardown do
    connection.drop_table :sites
    Database.remove_connection
  end

  test "www.x becomes x with the redirect on, and back" do
    before = insert("www.adam.com", "sub.example.com", "localhost", "www.com", "wwwx.example.com")

    migrate :up
    assert_equal [ [ "adam.com", true ], [ "sub.example.com", false ], [ "localhost", false ], [ "www.com", false ], [ "wwwx.example.com", false ] ], rows

    migrate :down
    assert_equal before, connection.select_values("SELECT domain FROM sites ORDER BY id")
    assert_equal %w[ id domain ], connection.columns(:sites).map(&:name)
  end

  private
    def connection
      Database.lease_connection
    end

    def insert(*domains)
      domains.each { connection.execute "INSERT INTO sites (domain) VALUES (#{connection.quote(it)})" }
    end

    def rows
      connection.select_all("SELECT domain, redirect_to_www FROM sites ORDER BY id").map do |row|
        [ row["domain"], ActiveModel::Type::Boolean.new.cast(row["redirect_to_www"]) ]
      end
    end

    def migrate(direction)
      capture_io { AddRedirectToWwwToSites.new.exec_migration(connection, direction) }
    end
end
