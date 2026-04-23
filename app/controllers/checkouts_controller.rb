class CheckoutsController < ApplicationController
  MIN_CHECKOUT_AMOUNT = 1_000  # Mayar minimum

  def create
    redirect_to hooks_path and return if Current.user.paid?

    coupon = Coupon.lookup(params[:coupon_code])
    if params[:coupon_code].present? && coupon.nil?
      redirect_to dashboard_path, alert: "Kode kupon ga valid atau sudah tidak aktif." and return
    end

    # Skip existing-invoice reuse when a coupon is being applied — the existing
    # invoice may have been created at a different price point.
    if coupon.nil? && (existing_link = reusable_existing_payment_link)
      redirect_to existing_link, allow_other_host: true and return
    end

    name = params[:name].to_s.strip.presence || fallback_name
    mobile = params[:mobile].to_s.strip

    unless valid_mobile?(mobile)
      redirect_to dashboard_path, alert: "Nomor HP harus format 08xxxxxxxxxx" and return
    end

    amount = final_amount(coupon)

    payment = MayarClient.create_payment(
      name: name,
      email: Current.user.email_address,
      mobile: mobile,
      redirect_url: dashboard_url,
      amount: amount,
      description: payment_description(coupon, amount)
    )

    Current.user.update!(mayar_transaction_id: payment.id, mayar_payment_link: payment.link)

    redirect_to payment.link, allow_other_host: true
  rescue MayarClient::Error => e
    Rails.logger.error("Mayar checkout failed: #{e.message}")
    redirect_to dashboard_path, alert: "Gagal memulai pembayaran. Coba lagi beberapa saat lagi."
  end

  private

  def final_amount(coupon)
    return MayarClient::PAYMENT_AMOUNT if coupon.nil?
    [MayarClient::PAYMENT_AMOUNT - coupon.discount_amount, MIN_CHECKOUT_AMOUNT].max
  end

  def payment_description(coupon, amount)
    base = MayarClient::PAYMENT_DESCRIPTION
    coupon ? "#{base} (kode #{coupon.code}, harga Rp #{amount})" : base
  end

  def reusable_existing_payment_link
    return nil if Current.user.mayar_transaction_id.blank?
    return nil if Current.user.mayar_payment_link.blank?

    status = MayarClient.fetch_payment_status(Current.user.mayar_transaction_id)
    status.payable? ? Current.user.mayar_payment_link : nil
  rescue MayarClient::Error => e
    Rails.logger.warn("Existing Mayar payment unreachable, creating new one: #{e.message}")
    nil
  end

  def fallback_name
    Current.user.email_address.split("@").first.titleize
  end

  def valid_mobile?(mobile)
    mobile.match?(/\A08\d{8,12}\z/)
  end
end
