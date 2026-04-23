require "test_helper"

class MayarClientTest < ActiveSupport::TestCase
  setup do
    Rails.application.credentials.config[:mayar] = {
      base_url: "https://api.mayar.test/hl/v1",
      api_key: "test-key"
    }
  end

  teardown do
    Rails.application.credentials.config.delete(:mayar)
  end

  test "create_payment POSTs to /payment/create and returns id + link" do
    stub_http_response({
      "statusCode" => 200,
      "messages" => "success",
      "data" => { "id" => "payment-abc", "link" => "https://xxx.myr.id/invoices/short123" }
    }) do
      result = MayarClient.create_payment(
        name: "William", email: "william@example.com",
        mobile: "081234567890", redirect_url: "https://app.example.com/dashboard"
      )
      assert_equal "payment-abc", result.id
      assert_equal "https://xxx.myr.id/invoices/short123", result.link
    end
  end

  test "create_payment raises Error on non-200 statusCode" do
    stub_http_response({ "statusCode" => 400, "messages" => "Bad Request" }) do
      assert_raises(MayarClient::Error) do
        MayarClient.create_payment(
          name: "x", email: "x@x.com", mobile: "081234567890", redirect_url: "https://x.com"
        )
      end
    end
  end

  test "create_payment raises Error on malformed JSON" do
    stub_http_raw("not-json") do
      assert_raises(MayarClient::Error) do
        MayarClient.create_payment(
          name: "x", email: "x@x.com", mobile: "081234567890", redirect_url: "https://x.com"
        )
      end
    end
  end

  test "fetch_payment_status GETs /payment/{id} and returns status struct" do
    stub_http_response({
      "statusCode" => 200,
      "data" => { "id" => "payment-abc", "status" => "paid", "amount" => 25_000 }
    }) do
      result = MayarClient.fetch_payment_status("payment-abc")
      assert_equal "paid", result.status
      assert_equal 25_000, result.amount
    end
  end

  test "fetch_payment_status raises Error when data missing" do
    stub_http_response({ "statusCode" => 200 }) do
      assert_raises(MayarClient::Error) do
        MayarClient.fetch_payment_status("payment-abc")
      end
    end
  end

  private

  def stub_http_response(body_hash, &block)
    stub_http_raw(JSON.dump(body_hash), &block)
  end

  def stub_http_raw(body_string, &block)
    fake = FakeNetHTTPResponse.new(body_string)
    stub_class_method(Net::HTTP, :start, fake, &block)
  end

  class FakeNetHTTPResponse < Net::HTTPSuccess
    def initialize(body_string)
      super("1.1", "200", "OK")
      @body_string = body_string
    end

    def body = @body_string
  end
end
