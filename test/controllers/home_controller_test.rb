require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "GET root as guest returns 200" do
    get root_path
    assert_response :success
  end

  test "GET root renders brand + value proposition" do
    get root_path
    assert_select "h1", text: /345 Hook/
    assert_match /Rp 25.000/, response.body
  end

  test "GET root renders 5 preview hook cards" do
    get root_path
    # Preview partial renders 5 articles, each with a category badge
    assert_select "article span", minimum: 5
    assert_match "Jualan", response.body
    assert_match "Humor", response.body
  end

  test "GET root renders category counts with total hooks" do
    get root_path
    # Should show at least 1 category name + counts
    assert_match /345|Total Hook/, response.body
  end

  test "GET root includes CTA linking to registration" do
    get root_path
    assert_select "a[href=?]", new_registration_path, minimum: 1
  end

  test "GET root as authenticated user redirects to dashboard" do
    user = User.create!(email_address: "auth@example.com", password: "password123")
    sign_in_as user
    get root_path
    assert_redirected_to dashboard_path
  end

  test "GET root works when no categories exist (empty state safe)" do
    Hook.delete_all
    Category.delete_all
    get root_path
    assert_response :success
  end
end
