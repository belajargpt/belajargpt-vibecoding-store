namespace :mayar do
  desc "Register webhook URL with Mayar. ENV: HOST=https://kumpulanhook.belajarcodex.com"
  task register_webhook: :environment do
    host = ENV["HOST"] or abort("HOST env var required, e.g. HOST=https://kumpulanhook.belajarcodex.com")

    token = Rails.application.credentials.dig(:mayar, :webhook_token) ||
            Rails.application.credentials.dig(:mayar, :webhook_secret)
    abort("Missing mayar.webhook_token (or webhook_secret) in credentials") if token.blank?

    webhook_url = "#{host.sub(%r{/$}, '')}/webhooks/mayar/#{token}"

    require "net/http"
    require "json"

    base_url = Rails.application.credentials.dig(:mayar, :base_url) || "https://api.mayar.id/hl/v1"
    api_key = Rails.application.credentials.dig(:mayar, :api_key) ||
              Rails.application.credentials.dig(:mayar, :api_key_production)
    abort("Missing mayar.api_key in credentials") if api_key.blank?

    uri = URI.join("#{base_url}/", "webhook/register")
    request = Net::HTTP::Post.new(uri)
    request["Authorization"] = "Bearer #{api_key}"
    request["Content-Type"] = "application/json"
    request.body = { urlHook: webhook_url }.to_json

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(request) }

    puts "Registering webhook: #{webhook_url}"
    puts "HTTP #{response.code}"
    puts response.body
  end

  desc "Trigger a Mayar webhook test delivery"
  task test_webhook: :environment do
    host = ENV["HOST"] or abort("HOST env var required")
    token = Rails.application.credentials.dig(:mayar, :webhook_token) ||
            Rails.application.credentials.dig(:mayar, :webhook_secret)
    webhook_url = "#{host.sub(%r{/$}, '')}/webhooks/mayar/#{token}"

    require "net/http"; require "json"
    base_url = Rails.application.credentials.dig(:mayar, :base_url) || "https://api.mayar.id/hl/v1"
    api_key = Rails.application.credentials.dig(:mayar, :api_key) ||
              Rails.application.credentials.dig(:mayar, :api_key_production)

    uri = URI.join("#{base_url}/", "webhook/test")
    request = Net::HTTP::Post.new(uri)
    request["Authorization"] = "Bearer #{api_key}"
    request["Content-Type"] = "application/json"
    request.body = { urlHook: webhook_url }.to_json

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(request) }
    puts "HTTP #{response.code}: #{response.body}"
  end
end
