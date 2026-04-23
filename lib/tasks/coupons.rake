namespace :coupons do
  desc "Seed or refresh the TESTING24K coupon (and any others defined here)"
  task seed: :environment do
    test_coupon = Coupon.find_or_initialize_by(code: "TESTING24K")
    test_coupon.assign_attributes(discount_amount: 24_000, active: true)
    test_coupon.save!
    puts "Upserted coupon: #{test_coupon.code} (discount Rp #{test_coupon.discount_amount}, active=#{test_coupon.active})"

    puts ""
    puts "All coupons:"
    Coupon.order(:code).find_each do |c|
      puts "  #{c.code.ljust(15)} -Rp #{c.discount_amount.to_s.rjust(7)}  #{c.active ? 'ACTIVE' : 'inactive'}"
    end
  end

  desc "Deactivate a coupon by code. Usage: bin/rails 'coupons:deactivate[TESTING24K]'"
  task :deactivate, [:code] => :environment do |_t, args|
    code = args[:code] or abort("Pass code, e.g. bin/rails 'coupons:deactivate[TESTING24K]'")
    coupon = Coupon.find_by(code: code.upcase) or abort("Coupon #{code} not found")
    coupon.update!(active: false)
    puts "Deactivated: #{coupon.code}"
  end
end
