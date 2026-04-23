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

    test "POST with wrong token returns 404" do
      post "/webhooks/mayar/wrong-token", params: { event: "payment.received", data: { id: "pay-001" } }
      assert_response :not_found
    end

    test "POST with valid token and paid status activates user" do
      stub_status("paid") do
        post webhook_url("pay-001")
      end
      assert_response :ok
      @user.reload
      assert @user.paid?
    end

    test "POST with valid token but unpaid status does not activate user" do
      stub_status("unpaid") do
        post webhook_url("pay-001")
      end
      assert_response :ok
      @user.reload
      assert_not @user.paid?
    end

    test "POST for unknown payment id returns 200 without error" do
      stub_status("paid") do
        post webhook_url("pay-unknown")
      end
      assert_response :ok
    end

    test "duplicate webhook (retry after activation) is idempotent" do
      @user.update!(paid_at: 1.hour.ago)
      original_paid_at = @user.paid_at

      stub_status("paid") do
        post webhook_url("pay-001")
      end

      assert_response :ok
      @user.reload
      assert_in_delta original_paid_at.to_f, @user.paid_at.to_f, 0.001
    end

    test "non payment.received events are ignored" do
      called = false
      stub_called_tracker = ->(_id) {
        called = true
        MayarClient::PaymentStatus.new(id: "x", status: "paid")
      }

      stub_class_method(MayarClient, :fetch_payment_status, stub_called_tracker) do
        post "/webhooks/mayar/#{@token}", params: { event: "payment.reminder", data: { id: "pay-001" } }
      end

      assert_response :ok
      assert_not called, "fetch_payment_status should not run for payment.reminder"
      @user.reload
      assert_not @user.paid?
    end

    test "Mayar fetch error still returns 200 (Mayar will retry)" do
      fetch_fails = ->(_id) { raise MayarClient::Error, "Mayar transient error" }

      stub_class_method(MayarClient, :fetch_payment_status, fetch_fails) do
        post webhook_url("pay-001")
      end

      assert_response :ok
      @user.reload
      assert_not @user.paid?
    end

    private

    def webhook_url(payment_id)
      "/webhooks/mayar/#{@token}"
    end

    def stub_status(status_string, &block)
      fake_status = MayarClient::PaymentStatus.new(id: "pay-x", status: status_string)
      stub_class_method(MayarClient, :fetch_payment_status, fake_status) do
        yield
      end
    end

    def post(path, params: nil)
      super(path, params: (params || { event: "payment.received", data: { id: "pay-001" } }).to_json,
            headers: { "Content-Type" => "application/json" })
    end
  end
end
