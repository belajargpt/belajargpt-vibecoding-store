require "test_helper"

class CheckoutsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email_address: "checkout@example.com", password: "password123")
    sign_in_as @user
  end

  test "POST /checkout creates Mayar payment, stores tx_id + link, redirects" do
    fake = MayarClient::PaymentRequest.new(id: "payment-999", link: "https://xxx.myr.id/invoices/abc")

    stub_class_method(MayarClient, :create_payment, fake) do
      post checkout_path, params: { name: "William", mobile: "081234567890" }
    end

    @user.reload
    assert_equal "payment-999", @user.mayar_transaction_id
    assert_equal "https://xxx.myr.id/invoices/abc", @user.mayar_payment_link
    assert_nil @user.paid_at
    assert_redirected_to "https://xxx.myr.id/invoices/abc"
  end

  test "POST /checkout without coupon uses full Rp 25.000" do
    captured = nil
    capture = ->(**kwargs) {
      captured = kwargs
      MayarClient::PaymentRequest.new(id: "p1", link: "https://x.com")
    }
    stub_class_method(MayarClient, :create_payment, capture) do
      post checkout_path, params: { name: "William", mobile: "081234567890" }
    end
    assert_equal 25_000, captured[:amount]
  end

  test "POST /checkout with valid coupon reduces amount and annotates description" do
    captured = nil
    capture = ->(**kwargs) {
      captured = kwargs
      MayarClient::PaymentRequest.new(id: "p2", link: "https://x.com")
    }
    stub_class_method(MayarClient, :create_payment, capture) do
      post checkout_path, params: { name: "W", mobile: "081234567890", coupon_code: "TESTING24K" }
    end
    assert_equal 1_000, captured[:amount]
    assert_match(/TESTING24K/, captured[:description])
    assert_match(/Rp 1000/, captured[:description])
  end

  test "POST /checkout with lowercase coupon code still applies (case-insensitive)" do
    captured_amount = nil
    capture = ->(**kwargs) {
      captured_amount = kwargs[:amount]
      MayarClient::PaymentRequest.new(id: "p3", link: "https://x.com")
    }
    stub_class_method(MayarClient, :create_payment, capture) do
      post checkout_path, params: { name: "W", mobile: "081234567890", coupon_code: "testing24k" }
    end
    assert_equal 1_000, captured_amount
  end

  test "POST /checkout with invalid coupon rejects before Mayar call" do
    called = false
    stub_class_method(MayarClient, :create_payment, ->(**_) { called = true; raise "should not call" }) do
      post checkout_path, params: { name: "W", mobile: "081234567890", coupon_code: "FAKECODE" }
    end
    assert_redirected_to dashboard_path
    assert_not called
    follow_redirect!
    assert_match /kupon ga valid/i, response.body
  end

  test "POST /checkout with inactive coupon is rejected" do
    Coupon.create!(code: "DEAD", discount_amount: 5000, active: false)
    stub_class_method(MayarClient, :create_payment, ->(**_) { raise "should not call" }) do
      post checkout_path, params: { name: "W", mobile: "081234567890", coupon_code: "DEAD" }
    end
    assert_redirected_to dashboard_path
  end

  test "POST /checkout with coupon bigger than price falls back to MIN_CHECKOUT_AMOUNT" do
    Coupon.create!(code: "WHOPPER", discount_amount: 99_999, active: true)
    captured_amount = nil
    capture = ->(**kwargs) {
      captured_amount = kwargs[:amount]
      MayarClient::PaymentRequest.new(id: "p4", link: "https://x.com")
    }
    stub_class_method(MayarClient, :create_payment, capture) do
      post checkout_path, params: { name: "W", mobile: "081234567890", coupon_code: "WHOPPER" }
    end
    assert_equal CheckoutsController::MIN_CHECKOUT_AMOUNT, captured_amount
  end

  test "POST /checkout with coupon skips reuse of existing invoice" do
    # pre-existing invoice at full price
    @user.update!(mayar_transaction_id: "old-1", mayar_payment_link: "https://old.link")

    # stub fetch to say it's still payable
    stub_class_method(MayarClient, :fetch_payment_status, ->(_id) {
      MayarClient::PaymentStatus.new(id: "old-1", status: "unpaid")
    }) do
      # and a create_payment stub for the new (discounted) invoice
      new_payment = MayarClient::PaymentRequest.new(id: "p-new", link: "https://new.link")
      stub_class_method(MayarClient, :create_payment, new_payment) do
        post checkout_path, params: { name: "W", mobile: "081234567890", coupon_code: "TESTING24K" }
      end
    end

    assert_redirected_to "https://new.link"
    assert_equal "p-new", @user.reload.mayar_transaction_id
  end

  test "POST /checkout falls back to email-derived name when blank" do
    captured = nil
    capture = ->(**kwargs) {
      captured = kwargs
      MayarClient::PaymentRequest.new(id: "p1", link: "https://x.com")
    }
    stub_class_method(MayarClient, :create_payment, capture) do
      post checkout_path, params: { name: "", mobile: "081234567890" }
    end
    assert_equal "Checkout", captured[:name]
    assert_equal "checkout@example.com", captured[:email]
    assert_equal "081234567890", captured[:mobile]
  end

  test "POST /checkout with invalid mobile redirects to paywall with alert" do
    post checkout_path, params: { name: "W", mobile: "9999" }
    assert_redirected_to dashboard_path
    follow_redirect!
    assert_match /Nomor HP/, response.body
  end

  test "POST /checkout with blank mobile redirects with alert" do
    post checkout_path, params: { name: "W", mobile: "" }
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
      post checkout_path, params: { name: "W", mobile: "081234567890" }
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
