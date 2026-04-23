require "test_helper"

class DashboardControllerTest < ActionDispatch::IntegrationTest
  setup do
    @unpaid = User.create!(email_address: "unpaid@example.com", password: "password123")
    @paid = User.create!(email_address: "paid@example.com", password: "password123", paid_at: Time.current)
  end

  test "GET /dashboard requires authentication" do
    get dashboard_path
    assert_redirected_to new_session_path
  end

  test "GET /dashboard as unpaid user renders paywall" do
    sign_in_as @unpaid
    get dashboard_path
    assert_response :success
    assert_select "h1", /Unlock/
    assert_match "Rp 25.000", response.body
  end

  test "GET /dashboard as paid user redirects to hooks library" do
    sign_in_as @paid
    get dashboard_path
    assert_redirected_to hooks_path
  end
end
