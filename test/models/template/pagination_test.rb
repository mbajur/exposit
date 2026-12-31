require "test_helper"

class TemplatePaginationTest < ActiveSupport::TestCase
  test "the fields" do
    pagination = paginate(items: 17, page_size: 5, page: "3", url: "/work")

    assert_equal %w[ current_offset current_page items page_param page_size pages parts previous next ], pagination.keys
    assert_equal [ 10, 3, 17, "page", 5, 4 ], pagination.values_at("current_offset", "current_page", "items", "page_param", "page_size", "pages")
    assert_equal({ "title" => "&laquo; Previous", "url" => "/work?page=2", "is_link" => true }, pagination["previous"])
    assert_equal({ "title" => "Next &raquo;", "url" => "/work?page=4", "is_link" => true }, pagination["next"])
    assert_equal({ "title" => "3", "url" => nil, "is_link" => false }, pagination["parts"][2])
    assert_equal({ "title" => "4", "url" => "/work?page=4", "is_link" => true }, pagination["parts"][3])
  end

  test "the first page has no parameter, and other parameters are kept" do
    assert_equal "/work", paginate(page: "2", url: "/work")["previous"]["url"]
    assert_equal "/work?a=1", paginate(page: "2", url: "/work?a=1")["previous"]["url"]
    assert_equal "/work?a=1&page=3", paginate(page: "2", url: "/work?a=1")["next"]["url"]
  end

  test "there is no previous page on the first and no next one on the last" do
    assert_nil paginate(page: "1")["previous"]
    assert_nil paginate(page: "10")["next"]
  end

  test "parts leave out the pages far from the current one" do
    {
      1 => "1 2 3 … 10", 3 => "1 2 3 4 5 … 10", 5 => "1 … 3 4 5 6 7 … 10", 9 => "1 … 7 8 9 10", 10 => "1 … 8 9 10"
    }.each { |page, expected| assert_equal expected, titles(page: page) }

    assert_equal "1 … 5 … 10", titles(page: 5, window_size: 1)
    assert_equal (1..10).to_a.join(" "), titles(page: 5, window_size: 10**12)
    assert_equal "1 2", titles(items: 11)
  end

  test "nothing to page through" do
    assert_equal [ 1, 1, [], nil, nil ], paginate(items: 10).values_at("current_page", "pages", "parts", "previous", "next")
    assert_equal [ 1, 0, 0, [] ], paginate(items: 0, page: "4").values_at("current_page", "current_offset", "pages", "parts")
  end

  test "a page number that isn't one is the first page, and one past the end the last" do
    [ nil, "", "0", "-1", "-99999999999999999999", "abc", "2abc", "1.5", "1e3", "2\n3", "2; DROP TABLE blocks", [ "2" ], { "a" => "2" } ].each do |page|
      assert_equal 1, paginate(page: page)["current_page"], page.inspect
    end
    { "2" => 2, "02" => 2, " 2 " => 2, "11" => 10, "9" * 400 => 10 }.each do |page, expected|
      assert_equal expected, paginate(page: page)["current_page"]
    end
  end

  test "the page size is a number or text from 1 to 250, and 20 if it isn't a size" do
    { 5 => 5, "5" => 5, " 05 " => 5, 1 => 1, 250 => 250, 251 => 250, "99999999999999999999" => 250,
      nil => 20, "" => 20, "many" => 20, 0 => 20, "0" => 20, -5 => 20, "-5" => 20, 2.5 => 20, true => 20, [ 5 ] => 20 }.each do |size, expected|
      assert_equal expected, paginate(page_size: size)["page_size"], size.inspect
    end
  end

  private
    def paginate(items: 100, page_size: 10, **)
      Template::Pagination.new(items:, page_size:, **).to_h
    end

    def titles(**)
      paginate(**)["parts"].map { it["title"].sub("&hellip;", "…") }.join(" ")
    end
end
