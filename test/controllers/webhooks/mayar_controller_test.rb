require "test_helper"

module Webhooks
  class MayarControllerTest < ActionDispatch::IntegrationTest
    setup do
      @token = Rails.application.credentials.dig(:mayar, :webhook_token) ||
               Rails.application.credentials.dig(:mayar, :webhook_secret) ||
               "test-token-fallback"

      @user = User.create!(
        email_address: "pending@example.com",
        password: "password123",
        mayar_transaction_id: "pay-001"
      )
    end

    test "wrong token returns 404" do
      post "/webhooks/mayar/wrong-token", params: payment_received("pay-001").to_json, headers: json_headers
      assert_response :not_found
    end

    test "valid token + SUCCESS status + positive amount activates user by tx_id" do
      post webhook_path, params: payment_received("pay-001", status: "SUCCESS", amount: 25_000).to_json, headers: json_headers
      assert_response :ok
      assert @user.reload.paid?
    end

    test "status 'paid' (lowercase) also activates" do
      post webhook_path, params: payment_received("pay-001", status: "paid", amount: 25_000).to_json, headers: json_headers
      assert_response :ok
      assert @user.reload.paid?
    end

    test "status 'Paid' (mixed case) also activates" do
      post webhook_path, params: payment_received("pay-001", status: "Paid", amount: 25_000).to_json, headers: json_headers
      assert_response :ok
      assert @user.reload.paid?
    end

    test "non-paid status (e.g., unpaid) does not activate" do
      post webhook_path, params: payment_received("pay-001", status: "unpaid", amount: 25_000).to_json, headers: json_headers
      assert_response :ok
      assert_not @user.reload.paid?
    end

    test "zero amount does not activate (guards against reminders/tests)" do
      post webhook_path, params: payment_received("pay-001", status: "SUCCESS", amount: 0).to_json, headers: json_headers
      assert_response :ok
      assert_not @user.reload.paid?
    end

    test "unknown payment id + unknown email still returns 200" do
      post webhook_path, params: payment_received("pay-unknown", status: "SUCCESS", amount: 25_000).to_json, headers: json_headers
      assert_response :ok
    end

    test "duplicate webhook after activation is idempotent" do
      @user.update!(paid_at: 1.hour.ago)
      original = @user.paid_at
      post webhook_path, params: payment_received("pay-001", status: "SUCCESS", amount: 25_000).to_json, headers: json_headers
      assert_response :ok
      assert_in_delta original.to_f, @user.reload.paid_at.to_f, 0.001
    end

    test "non payment.received events are ignored without reading payment data" do
      post webhook_path,
           params: { event: "payment.reminder", data: { id: "pay-001", status: "SUCCESS", amount: 25_000 } }.to_json,
           headers: json_headers
      assert_response :ok
      assert_not @user.reload.paid?
    end

    test "accepts payment id from data.transactionId" do
      post webhook_path,
           params: { event: "payment.received", data: { transactionId: "pay-001", status: "SUCCESS", amount: 25_000 } }.to_json,
           headers: json_headers
      assert_response :ok
      assert @user.reload.paid?
    end

    test "falls back to customer email lookup when mayar_transaction_id does not match" do
      user = User.create!(email_address: "email-match@example.com", password: "password123")

      post webhook_path,
           params: { event: "payment.received",
                     data: { id: "pay-999", status: "SUCCESS", amount: 25_000,
                             customerEmail: "email-match@example.com" } }.to_json,
           headers: json_headers

      assert_response :ok
      assert user.reload.paid?
      assert_equal "pay-999", user.mayar_transaction_id
    end

    test "email lookup is case-insensitive" do
      user = User.create!(email_address: "casey@example.com", password: "password123")
      post webhook_path,
           params: { event: "payment.received",
                     data: { id: "pay-casey", status: "SUCCESS", amount: 25_000,
                             customerEmail: "CASEY@Example.COM" } }.to_json,
           headers: json_headers
      assert_response :ok
      assert user.reload.paid?
    end

    test "payment.received without id AND without email returns 200 without error" do
      post webhook_path,
           params: { event: "payment.received", data: { status: "SUCCESS", amount: 25_000 } }.to_json,
           headers: json_headers
      assert_response :ok
    end

    private

    def webhook_path
      "/webhooks/mayar/#{@token}"
    end

    def json_headers
      { "Content-Type" => "application/json" }
    end

    def payment_received(payment_id, status: "SUCCESS", amount: 25_000, **extras)
      { event: "payment.received",
        data: { id: payment_id, status: status, amount: amount }.merge(extras) }
    end
  end
end
