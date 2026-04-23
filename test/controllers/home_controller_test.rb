require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "GET root returns 200" do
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
end
