require "test_helper"

class CouponTest < ActiveSupport::TestCase
  test "valid coupon with code + discount_amount" do
    c = Coupon.new(code: "NEW5K", discount_amount: 5_000)
    assert c.valid?
  end

  test "code required" do
    assert_not Coupon.new(code: "", discount_amount: 1000).valid?
  end

  test "discount_amount must be positive" do
    assert_not Coupon.new(code: "ZERO", discount_amount: 0).valid?
    assert_not Coupon.new(code: "NEG", discount_amount: -1000).valid?
  end

  test "code is normalized (upcased + trimmed) on save" do
    c = Coupon.create!(code: "  newcode ", discount_amount: 1000)
    assert_equal "NEWCODE", c.code
  end

  test "code uniqueness enforced (post-normalization)" do
    Coupon.create!(code: "DUPE", discount_amount: 1000)
    dupe = Coupon.new(code: "dupe", discount_amount: 2000)
    assert_not dupe.valid?
  end

  test "active scope returns only active coupons" do
    assert_includes Coupon.active, coupons(:testing)
    assert_not_includes Coupon.active, coupons(:inactive)
  end

  test "Coupon.lookup finds active by case-insensitive code" do
    assert_equal coupons(:testing), Coupon.lookup("testing24k")
    assert_equal coupons(:testing), Coupon.lookup("  TESTING24K  ")
  end

  test "Coupon.lookup returns nil for inactive coupons" do
    assert_nil Coupon.lookup("OLDPROMO")
  end

  test "Coupon.lookup returns nil for unknown code" do
    assert_nil Coupon.lookup("NOPE")
  end

  test "Coupon.lookup returns nil for blank input" do
    assert_nil Coupon.lookup("")
    assert_nil Coupon.lookup(nil)
  end
end
