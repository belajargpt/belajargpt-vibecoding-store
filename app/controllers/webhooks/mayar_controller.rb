module Webhooks
  class MayarController < ApplicationController
    allow_unauthenticated_access
    skip_forgery_protection

    # Mayar webhooks have NO HMAC signature. Defenses:
    #   1. URL obscurity — random :token in the path (primary auth — a 64-byte
    #      hex token is effectively unguessable and only Mayar + this app know it)
    #   2. Payload validation — require event=payment.received, status∈{paid,success},
    #      and amount>0 before activating a user
    #
    # Note on re-fetch: Mayar's docs + skill suggested GET /hl/v1/payment/{id}
    # as "primary defense", but in practice that endpoint returns 404 for paid
    # payment_request resources (observed live in production). Relying on it
    # silently drops real activations. We trust the webhook body instead and
    # keep re-fetch as best-effort informational only.
    PAID_STATUSES = %w[paid success].freeze

    def create
      return head :not_found unless valid_token?

      event = params[:event].to_s
      unless event == "payment.received"
        Rails.logger.info("Mayar webhook: ignoring event=#{event}")
        return head :ok
      end

      payment_id = extract_payment_id
      customer_email = extract_email
      status = extract_status
      amount = extract_amount

      unless payment_successful?(status, amount)
        Rails.logger.info("Mayar webhook: payment.received status=#{status} amount=#{amount} — skip activation")
        return head :ok
      end

      if payment_id.blank? && customer_email.blank?
        Rails.logger.warn("Mayar webhook: payment.received missing id and email, payload=#{safe_payload}")
        return head :ok
      end

      activate(payment_id: payment_id, customer_email: customer_email)

      head :ok
    end

    private

    def valid_token?
      expected = Rails.application.credentials.dig(:mayar, :webhook_token) ||
                 Rails.application.credentials.dig(:mayar, :webhook_secret)
      return false if expected.blank?
      ActiveSupport::SecurityUtils.secure_compare(params[:token].to_s, expected.to_s)
    end

    # Mayar mixes casing + location across endpoints. Accept anywhere.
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

    def extract_status
      (params.dig(:data, :status).presence || params[:status].presence).to_s
    end

    def extract_amount
      (params.dig(:data, :amount).presence || params[:amount].presence).to_i
    end

    def payment_successful?(status, amount)
      PAID_STATUSES.include?(status.downcase) && amount > 0
    end

    def activate(payment_id:, customer_email:)
      user = User.find_by(mayar_transaction_id: payment_id) if payment_id.present?
      user ||= User.find_by(email_address: customer_email) if customer_email.present?

      if user.nil?
        Rails.logger.warn("Mayar webhook: paid payment #{payment_id} / #{customer_email} has no matching user")
        return
      end

      return if user.paid?  # idempotent — webhook retry after success is a no-op

      user.update!(
        paid_at: Time.current,
        mayar_transaction_id: user.mayar_transaction_id.presence || payment_id
      )
      Rails.logger.info("Mayar webhook: activated user #{user.id} via #{payment_id}")
    end

    def safe_payload
      params.to_unsafe_h.except(:token, :mayar).inspect
    end
  end
end
