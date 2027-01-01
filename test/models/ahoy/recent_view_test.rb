require "test_helper"

class Ahoy::RecentViewTest < ActiveSupport::TestCase
  # For the requests at once to have connections of their own.
  self.use_transactional_tests = false

  teardown { Ahoy::RecentView.delete_all }

  test "of several requests at once one counts, also when the last one is long ago" do
    2.times do |i|
      assert_equal [ true ], claims_at_once.select(&:itself), "round #{i}"
      Ahoy::RecentView.update_all(counted_at: 31.minutes.ago)
    end
  end

  test "keeps neither the visitor token nor the page" do
    claim

    assert_equal %w[ counted_at digest ], Ahoy::RecentView.column_names.sort
    assert_match(/\A\h{64}\z/, Ahoy::RecentView.sole.digest)
  end

  test "deletes those that no longer matter" do
    freeze_time
    claim(path: "/old")
    travel 1.minute
    claim(path: "/recent")
    travel 29.minutes
    Ahoy::RecentView.delete_old

    assert_equal [ true, false ], [ claim(path: "/old"), claim(path: "/recent") ]
  end

  private
    def claim(path: "/")
      Ahoy::RecentView.claim(visitor_token: "a", path: path)
    end

    def claims_at_once
      start = Concurrent::CyclicBarrier.new(4)
      Array.new(4) do
        Thread.new { Ahoy::RecentView.connection_pool.with_connection { start.wait; claim } }
      end.map(&:value)
    end
end
