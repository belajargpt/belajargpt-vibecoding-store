require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "GET /registration/new renders the form" do
    get new_registration_path
    assert_response :success
    assert_select "h1", text: /Daftar/
    assert_select "input[type=email]"
    assert_select "input[type=password]"
  end

  test "POST /registration with valid params creates user and signs them in" do
    assert_difference -> { User.count }, 1 do
      post registration_path, params: { user: {
        email_address: "new@example.com",
        password: "password123",
        password_confirmation: "password123"
      } }
    end
    assert_redirected_to root_url
    follow_redirect!
    assert_match /akun kamu/i, flash[:notice] || @response.body
  end

  test "POST /registration with duplicate email rerenders form" do
    User.create!(email_address: "existing@example.com", password: "password123")
    assert_no_difference -> { User.count } do
      post registration_path, params: { user: {
        email_address: "existing@example.com",
        password: "password123",
        password_confirmation: "password123"
      } }
    end
    assert_response :unprocessable_entity
  end

  test "POST /registration with short password rerenders form" do
    assert_no_difference -> { User.count } do
      post registration_path, params: { user: {
        email_address: "short@example.com",
        password: "1234567",
        password_confirmation: "1234567"
      } }
    end
    assert_response :unprocessable_entity
  end

  test "POST /registration with mismatched confirmation rerenders form" do
    assert_no_difference -> { User.count } do
      post registration_path, params: { user: {
        email_address: "mismatch@example.com",
        password: "password123",
        password_confirmation: "different123"
      } }
    end
    assert_response :unprocessable_entity
  end
end
