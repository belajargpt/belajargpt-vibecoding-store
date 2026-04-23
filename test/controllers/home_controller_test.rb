require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "GET root as guest returns 200" do
    get root_path
    assert_response :success
  end

  test "GET root renders brand name" do
    get root_path
    assert_select "h1", text: /KumpulanHook/
  end

  test "GET root includes value proposition copy" do
    get root_path
    assert_match /345 hook/, response.body
  end

  test "GET root as authenticated user redirects to dashboard" do
    user = User.create!(email_address: "auth@example.com", password: "password123")
    sign_in_as user
    get root_path
    assert_redirected_to dashboard_path
  end
end
