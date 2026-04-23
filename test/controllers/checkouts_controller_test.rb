require "test_helper"

class CheckoutsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email_address: "checkout@example.com", password: "password123")
    sign_in_as @user
  end

  test "POST /checkout creates Mayar payment, stores mayar_transaction_id, redirects to payment link" do
    fake = MayarClient::PaymentRequest.new(id: "payment-999", link: "https://xxx.myr.id/invoices/abc")

    stub_class_method(MayarClient, :create_payment, fake) do
      post checkout_path, params: { name: "William", mobile: "081234567890" }
    end

    @user.reload
    assert_equal "payment-999", @user.mayar_transaction_id
    assert_nil @user.paid_at  # payment intent only — webhook sets paid_at (U8)
    assert_redirected_to "https://xxx.myr.id/invoices/abc"
  end

  test "POST /checkout forwards user email and fallback name to Mayar" do
    captured_args = nil
    capture_call = ->(**kwargs) {
      captured_args = kwargs
      MayarClient::PaymentRequest.new(id: "p1", link: "https://x.com")
    }

    stub_class_method(MayarClient, :create_payment, capture_call) do
      post checkout_path, params: { name: "", mobile: "081234567890" }
    end

    assert_equal "Checkout", captured_args[:name]  # derived from email prefix "checkout"
    assert_equal "checkout@example.com", captured_args[:email]
    assert_equal "081234567890", captured_args[:mobile]
  end

  test "POST /checkout with invalid mobile redirects to paywall with alert" do
    post checkout_path, params: { name: "William", mobile: "9999" }
    assert_redirected_to dashboard_path
    follow_redirect!
    assert_match /Nomor HP/, response.body
  end

  test "POST /checkout with blank mobile redirects with alert" do
    post checkout_path, params: { name: "William", mobile: "" }
    assert_redirected_to dashboard_path
  end

  test "POST /checkout as paid user redirects straight to /hooks without hitting Mayar" do
    @user.update!(paid_at: Time.current)
    called = false

    stub_class_method(MayarClient, :create_payment, ->(**_) { called = true; raise "should not be called" }) do
      post checkout_path, params: { name: "x", mobile: "081234567890" }
    end

    assert_redirected_to hooks_path
    assert_not called
  end

  test "POST /checkout handles Mayar error gracefully" do
    stub_class_method(MayarClient, :create_payment, ->(**_) { raise MayarClient::Error, "Mayar down" }) do
      post checkout_path, params: { name: "William", mobile: "081234567890" }
    end

    assert_redirected_to dashboard_path
    follow_redirect!
    assert_match /Gagal memulai pembayaran/, response.body
  end

  test "POST /checkout requires authentication" do
    sign_out
    post checkout_path, params: { name: "x", mobile: "081234567890" }
    assert_redirected_to new_session_path
  end
end
