require "test_helper"

class HooksControllerTest < ActionDispatch::IntegrationTest
  include SessionTestHelper

  setup do
    @paid_user = User.create!(email_address: "paid@example.com", password: "password123", paid_at: Time.current)
    @cat_edukasi = categories(:edukasi)
    @cat_humor = categories(:humor)
    # hooks(:one) is published + edukasi; hooks(:two) is unpublished + humor
  end

  test "GET /hooks requires authentication" do
    get hooks_path
    assert_redirected_to new_session_path
  end

  test "GET /hooks as authenticated unpaid user redirects to dashboard paywall" do
    unpaid = User.create!(email_address: "unpaid-for-hooks@example.com", password: "password123")
    sign_in_as unpaid
    get hooks_path
    assert_redirected_to dashboard_path
  end

  test "GET /hooks as paid user returns 200 with published hooks" do
    sign_in_as @paid_user
    get hooks_path
    assert_response :success
    assert_select "h1", /Library Hook/
    assert_match hooks(:one).hook_formula, response.body
  end

  test "GET /hooks excludes unpublished hooks" do
    sign_in_as @paid_user
    get hooks_path
    assert_no_match hooks(:two).hook_formula, response.body
  end

  test "GET /hooks?category_id filters by category" do
    sign_in_as @paid_user
    Hook.create!(hook_formula: "Humor filter test [X]", category: @cat_humor, published: true)
    Hook.create!(hook_formula: "Edukasi filter test [X]", category: @cat_edukasi, published: true)

    get hooks_path(category_id: @cat_humor.id)
    assert_match "Humor filter test", response.body
    assert_no_match "Edukasi filter test", response.body
  end

  test "GET /hooks?q performs case-insensitive search on formula" do
    sign_in_as @paid_user
    get hooks_path(q: "FIXTURE HOOK formula ONE")
    assert_match hooks(:one).hook_formula, response.body
  end

  test "GET /hooks?q also matches description" do
    sign_in_as @paid_user
    get hooks_path(q: "test") # fixture description: "Fixture hook untuk test"
    assert_match hooks(:one).hook_formula, response.body
  end

  test "GET /hooks?q= empty returns all hooks (no error)" do
    sign_in_as @paid_user
    get hooks_path(q: "")
    assert_response :success
  end

  test "GET /hooks?q with SQL wildcard chars is escaped (no SQL injection)" do
    sign_in_as @paid_user
    # % would match everything if unsanitized; escaped it matches literal %
    get hooks_path(q: "%")
    assert_response :success
    # fixture formulas don't contain literal %, so result should be empty
    assert_no_match hooks(:one).hook_formula, response.body
  end

  test "GET /hooks?category_id invalid returns empty list (no 500)" do
    sign_in_as @paid_user
    get hooks_path(category_id: 999_999)
    assert_response :success
  end

  test "view renders copy button targeting the formula" do
    sign_in_as @paid_user
    get hooks_path
    assert_select "[data-controller=clipboard]"
    assert_select "[data-clipboard-target=source]"
    assert_select "button[data-action='clipboard#copy']"
  end
end
