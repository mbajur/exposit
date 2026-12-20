require "test_helper"

class LayoutHelperTest < ActionView::TestCase
  include Exposit::Admin::LayoutHelper

  test "by default the admin menu is shown, with padding" do
    assert_equal true, page_frame_top_bar
    assert_not page_frame_full_width?
  end

  test "a view can hide the top bar and the padding" do
    page_frame top_bar: false, full_width: true

    assert_equal false, page_frame_top_bar
    assert page_frame_full_width?
  end

  test "a view can replace the top bar with its own markup" do
    page_frame { tag.nav("Custom", id: "custom-bar") }

    assert_dom_equal %(<nav id="custom-bar">Custom</nav>), page_frame_top_bar
    assert_not page_frame_full_width?
  end
end
