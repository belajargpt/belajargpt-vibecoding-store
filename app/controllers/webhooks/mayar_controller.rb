module Webhooks
  class MayarController < ApplicationController
    # Webhooks are machine-to-machine; CSRF doesn't apply and we don't have a
    # session cookie to resume — drop auth entirely.
    allow_unauthenticated_access
    skip_forgery_protection

    # Mayar webhooks have NO HMAC signature. Defense-in-depth per docs.mayar.id
    # and the dhh-vibecoding:mayar-payment-integration skill:
    #   1. URL obscurity — random :token in the path (only Mayar + this app know it)
    #   2. Re-fetch payment status from Mayar before mutating user state
    #      (forging a payload can't fake GET /hl/v1/payment/{id} response)
    def create
      return head :not_found unless valid_token?

      event = params[:event].to_s
      unless event == "payment.received"
        # Ignore payment.reminder, shipper.*, membership.*, etc.
        Rails.logger.info("Mayar webhook: ignoring event=#{event}")
        return head :ok
      end

      payment_id = extract_payment_id
      if payment_id.blank?
        Rails.logger.warn("Mayar webhook: payment.received missing payment id, payload=#{params.to_unsafe_h.except(:token).inspect}")
        return head :ok
      end

      activate_user_if_paid(payment_id: payment_id, customer_email: extract_email)

      head :ok
    end

    private

    def valid_token?
      expected = Rails.application.credentials.dig(:mayar, :webhook_token) ||
                 Rails.application.credentials.dig(:mayar, :webhook_secret)
      return false if expected.blank?
      ActiveSupport::SecurityUtils.secure_compare(params[:token].to_s, expected.to_s)
    end

    # Mayar docs use different field names across the API surface
    # (skill example: data.id · history API spec: data.transactionId).
    # Accept any of them + a few common aliases.
    def extract_payment_id
      params.dig(:data, :id).presence ||
        params.dig(:data, :transactionId).presence ||
        params.dig(:data, :transaction_id).presence ||
        params[:transactionId].presence ||
        params[:id].presence
    end

    def extract_email
      (params.dig(:data, :customerEmail).presence ||
        params[:customerEmail].presence ||
        params.dig(:data, :email).presence).to_s.downcase
    end

    def activate_user_if_paid(payment_id:, customer_email:)
      status = MayarClient.fetch_payment_status(payment_id)
      return unless status.paid?

      user = User.find_by(mayar_transaction_id: payment_id)
      user ||= User.find_by(email_address: customer_email) if customer_email.present?

      if user.nil?
        Rails.logger.warn("Mayar webhook: paid payment #{payment_id} has no matching user (email=#{customer_email})")
        return
      end

      return if user.paid?  # idempotent — webhook retry after success is a no-op

      user.update!(
        paid_at: Time.current,
        mayar_transaction_id: user.mayar_transaction_id.presence || payment_id
      )
      Rails.logger.info("Mayar webhook: activated user #{user.id} via #{payment_id}")
    rescue MayarClient::Error => e
      Rails.logger.error("Mayar webhook fetch failed for #{payment_id}: #{e.message}")
      # Return 200 anyway — Mayar will retry, by then the upstream may recover.
      # No partial state risk: we haven't mutated the user.
    end
  end
end
