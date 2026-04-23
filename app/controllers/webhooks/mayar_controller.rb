module Webhooks
  class MayarController < ApplicationController
    # Webhooks are machine-to-machine; CSRF doesn't apply and we don't have a
    # session cookie to resume — drop auth entirely.
    allow_unauthenticated_access
    skip_forgery_protection

    # Mayar webhooks have NO HMAC signature. Our defense-in-depth is:
    #   1. URL obscurity — random :token in the path that only Mayar knows
    #   2. Re-fetch payment status from Mayar before mutating user state
    # See https://docs.mayar.id/ and skill dhh-vibecoding:mayar-payment-integration.
    def create
      return head :not_found unless valid_token?

      event = params[:event].to_s
      payment_id = params.dig(:data, :id) || params[:id]

      if event == "payment.received" && payment_id.present?
        activate_user_if_paid(payment_id)
      end

      head :ok
    end

    private

    def valid_token?
      expected = Rails.application.credentials.dig(:mayar, :webhook_token) ||
                 Rails.application.credentials.dig(:mayar, :webhook_secret)
      return false if expected.blank?
      ActiveSupport::SecurityUtils.secure_compare(params[:token].to_s, expected.to_s)
    end

    def activate_user_if_paid(payment_id)
      status = MayarClient.fetch_payment_status(payment_id)
      return unless status.paid?

      user = User.find_by(mayar_transaction_id: payment_id)
      if user.nil?
        Rails.logger.warn("Mayar webhook: paid payment #{payment_id} has no matching user")
        return
      end

      return if user.paid?  # idempotent — webhook retry after success is a no-op

      user.update!(paid_at: Time.current)
      Rails.logger.info("Mayar webhook: activated user #{user.id} via #{payment_id}")
    rescue MayarClient::Error => e
      Rails.logger.error("Mayar webhook fetch failed for #{payment_id}: #{e.message}")
      # Return 200 anyway — Mayar will retry, and by then status fetch may succeed
    end
  end
end
