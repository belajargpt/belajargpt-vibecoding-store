require "net/http"
require "uri"
require "json"

class MayarClient
  Error = Class.new(StandardError)

  PAYMENT_AMOUNT = 25_000
  PAYMENT_DESCRIPTION = "KumpulanHook — Lifetime Access (345 hook formula + 1,000+ contoh)"

  PaymentRequest = Struct.new(:id, :link, keyword_init: true)
  PaymentStatus = Struct.new(:id, :link, :status, :amount, keyword_init: true) do
    # Mayar uses inconsistent casing across endpoints (webhook payload shows
    # "SUCCESS" uppercase while GET /payment/{id} docs show "unpaid" lowercase).
    # Normalize everything for robust matching.
    PAID_VALUES = %w[paid success].freeze
    PAYABLE_VALUES = %w[unpaid pending].freeze

    def paid? = PAID_VALUES.include?(status.to_s.downcase)
    def payable? = PAYABLE_VALUES.include?(status.to_s.downcase)
  end

  def self.create_payment(name:, email:, mobile:, redirect_url:, amount: PAYMENT_AMOUNT, description: PAYMENT_DESCRIPTION, expires_in: 24.hours)
    new.create_payment(
      name: name, email: email, mobile: mobile,
      redirect_url: redirect_url, amount: amount,
      description: description, expires_in: expires_in
    )
  end

  def self.fetch_payment_status(payment_id)
    new.fetch_payment_status(payment_id)
  end

  def create_payment(name:, email:, mobile:, redirect_url:, amount:, description:, expires_in:)
    body = {
      name: name,
      email: email,
      amount: amount,
      mobile: mobile,
      redirectUrl: redirect_url,
      description: description,
      expiredAt: (Time.current + expires_in).iso8601(3)
    }

    response = post_json("payment/create", body)
    data = response.fetch("data") { raise Error, "Mayar response missing data: #{response.inspect}" }

    PaymentRequest.new(id: data["id"], link: data["link"])
  end

  def fetch_payment_status(payment_id)
    response = get_json("payment/#{payment_id}")
    data = response.fetch("data") { raise Error, "Mayar response missing data: #{response.inspect}" }

    PaymentStatus.new(id: data["id"], link: data["link"], status: data["status"], amount: data["amount"])
  end

  private

  def post_json(path, body)
    request = Net::HTTP::Post.new(uri_for(path))
    request["Authorization"] = "Bearer #{api_key}"
    request["Content-Type"] = "application/json"
    request["Accept"] = "application/json"
    request.body = JSON.dump(body)
    perform(request)
  end

  def get_json(path)
    request = Net::HTTP::Get.new(uri_for(path))
    request["Authorization"] = "Bearer #{api_key}"
    request["Accept"] = "application/json"
    perform(request)
  end

  def perform(request)
    uri = request.uri
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 15) do |http|
      http.request(request)
    end

    parsed = JSON.parse(response.body.presence || "{}")
    unless response.is_a?(Net::HTTPSuccess) && parsed["statusCode"].to_i == 200
      raise Error, "Mayar #{request.method} #{request.path} failed: #{response.code} #{parsed.inspect}"
    end

    parsed
  rescue JSON::ParserError => e
    raise Error, "Mayar returned invalid JSON: #{e.message}"
  rescue Net::OpenTimeout, Net::ReadTimeout => e
    raise Error, "Mayar request timed out: #{e.message}"
  end

  def uri_for(path)
    URI.join("#{base_url}/", path)
  end

  def base_url
    @base_url ||= credentials[:base_url].presence || "https://api.mayar.id/hl/v1"
  end

  def api_key
    @api_key ||= credentials[:api_key].presence || credentials[:api_key_production].presence ||
                 raise(Error, "Missing Mayar API key in credentials (mayar.api_key or mayar.api_key_production)")
  end

  def credentials
    Rails.application.credentials.mayar || {}
  end
end
