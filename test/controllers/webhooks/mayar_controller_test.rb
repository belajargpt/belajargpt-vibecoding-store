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
      post "/webhooks/mayar/wrong-token",
           params: payment_received("pay-001").to_json,
           headers: json_headers
      assert_response :not_found
    end

    test "valid token + paid status activates user (matched by mayar_transaction_id)" do
      stub_status("paid") do
        post webhook_path, params: payment_received("pay-001").to_json, headers: json_headers
      end
      assert_response :ok
      assert @user.reload.paid?
    end

    test "status SUCCESS (Mayar uppercase variant) activates user" do
      stub_status("SUCCESS") do
        post webhook_path, params: payment_received("pay-001").to_json, headers: json_headers
      end
      assert_response :ok
      assert @user.reload.paid?
    end

    test "status Paid (mixed case) activates user" do
      stub_status("Paid") do
        post webhook_path, params: payment_received("pay-001").to_json, headers: json_headers
      end
      assert_response :ok
      assert @user.reload.paid?
    end

    test "unpaid status does not activate user" do
      stub_status("unpaid") do
        post webhook_path, params: payment_received("pay-001").to_json, headers: json_headers
      end
      assert_response :ok
      assert_not @user.reload.paid?
    end

    test "unknown payment id still returns 200" do
      stub_status("paid") do
        post webhook_path, params: payment_received("pay-unknown").to_json, headers: json_headers
      end
      assert_response :ok
    end

    test "duplicate webhook after activation is idempotent" do
      @user.update!(paid_at: 1.hour.ago)
      original = @user.paid_at

      stub_status("paid") do
        post webhook_path, params: payment_received("pay-001").to_json, headers: json_headers
      end
      assert_response :ok
      assert_in_delta original.to_f, @user.reload.paid_at.to_f, 0.001
    end

    test "non payment.received events are ignored without fetching" do
      called = false
      tracker = ->(_id) { called = true; MayarClient::PaymentStatus.new(id: "x", status: "paid") }
      stub_class_method(MayarClient, :fetch_payment_status, tracker) do
        post webhook_path,
             params: { event: "payment.reminder", data: { id: "pay-001" } }.to_json,
             headers: json_headers
      end
      assert_response :ok
      assert_not called
      assert_not @user.reload.paid?
    end

    test "fetch error still returns 200 (Mayar retries)" do
      fetch_fails = ->(_id) { raise MayarClient::Error, "Mayar transient error" }
      stub_class_method(MayarClient, :fetch_payment_status, fetch_fails) do
        post webhook_path, params: payment_received("pay-001").to_json, headers: json_headers
      end
      assert_response :ok
      assert_not @user.reload.paid?
    end

    # Defensive field-name handling — Mayar docs show multiple shapes

    test "accepts payment id from data.transactionId" do
      stub_status("paid") do
        post webhook_path,
             params: { event: "payment.received", data: { transactionId: "pay-001" } }.to_json,
             headers: json_headers
      end
      assert_response :ok
      assert @user.reload.paid?
    end

    test "accepts payment id from top-level transactionId" do
      stub_status("paid") do
        post webhook_path,
             params: { event: "payment.received", transactionId: "pay-001" }.to_json,
             headers: json_headers
      end
      assert_response :ok
      assert @user.reload.paid?
    end

    test "falls back to customer email lookup when mayar_transaction_id does not match" do
      user = User.create!(
        email_address: "email-match@example.com",
        password: "password123"
        # NOTE: mayar_transaction_id left blank
      )

      stub_status("paid") do
        post webhook_path,
             params: { event: "payment.received",
                       data: { id: "pay-999", customerEmail: "email-match@example.com" } }.to_json,
             headers: json_headers
      end

      assert_response :ok
      assert user.reload.paid?
      assert_equal "pay-999", user.mayar_transaction_id  # backfilled during activation
    end

    test "email lookup is case-insensitive" do
      user = User.create!(email_address: "casey@example.com", password: "password123")

      stub_status("paid") do
        post webhook_path,
             params: { event: "payment.received",
                       data: { id: "pay-casey", customerEmail: "CASEY@Example.COM" } }.to_json,
             headers: json_headers
      end

      assert_response :ok
      assert user.reload.paid?
    end

    test "payment.received without any id returns 200 without fetching" do
      called = false
      tracker = ->(_id) { called = true; raise "unreachable" }
      stub_class_method(MayarClient, :fetch_payment_status, tracker) do
        post webhook_path,
             params: { event: "payment.received", data: { status: "paid" } }.to_json,
             headers: json_headers
      end
      assert_response :ok
      assert_not called
    end

    private

    def webhook_path
      "/webhooks/mayar/#{@token}"
    end

    def json_headers
      { "Content-Type" => "application/json" }
    end

    def payment_received(payment_id, extras = {})
      { event: "payment.received", data: { id: payment_id }.merge(extras) }
    end

    def stub_status(status_string, &block)
      fake = MayarClient::PaymentStatus.new(id: "x", status: status_string)
      stub_class_method(MayarClient, :fetch_payment_status, fake, &block)
    end
  end
end
