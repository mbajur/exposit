require "test_helper"

class AdminNodesTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    Current.site = @site
    sign_in create_user(@site)
  end

  test "renaming a parent in the admin moves its children's paths" do
    parent = create_exhibit(@site, title: "Projects")
    child = create_exhibit(@site, title: "When the dust settles", parent: parent)

    patch exposit_admin.exhibit_path(parent), params: { exhibit: { title: "Work" } }

    assert_redirected_to exposit_admin.edit_exhibit_path(parent)
    assert_equal "/work", parent.reload.path
    assert_equal "/work/when-the-dust-settles", child.reload.path
  end
end
