require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "valid user with email and password" do
    user = User.new(email_address: "a@b.com", password: "password123")
    assert user.valid?
  end

  test "email uniqueness enforced (case-insensitive via normalization)" do
    User.create!(email_address: "dupe@example.com", password: "password123")
    dup = User.new(email_address: "DUPE@example.com", password: "password123")
    assert_not dup.valid?
  end

  test "email normalized on save (lowercase + strip)" do
    user = User.create!(email_address: "  MIXED@Example.COM ", password: "password123")
    assert_equal "mixed@example.com", user.email_address
  end

  test "email format validation" do
    user = User.new(email_address: "not-an-email", password: "password123")
    assert_not user.valid?
    assert_includes user.errors[:email_address], "is invalid"
  end

  test "password minimum length 8" do
    user = User.new(email_address: "short@example.com", password: "1234567")
    assert_not user.valid?
  end

  test "paid_at defaults to nil and paid? returns false" do
    user = User.create!(email_address: "unpaid@example.com", password: "password123")
    assert_nil user.paid_at
    assert_not user.paid?
  end

  test "paid? returns true when paid_at is set" do
    user = User.create!(email_address: "paid@example.com", password: "password123", paid_at: Time.current)
    assert user.paid?
  end

  test "mayar_transaction_id unique at DB level" do
    User.create!(email_address: "a@example.com", password: "password123", mayar_transaction_id: "TX-1")
    assert_raises(ActiveRecord::RecordNotUnique) do
      User.create!(email_address: "b@example.com", password: "password123", mayar_transaction_id: "TX-1")
    end
  end

  test "two users can both have nil mayar_transaction_id" do
    User.create!(email_address: "nil1@example.com", password: "password123")
    assert_nothing_raised do
      User.create!(email_address: "nil2@example.com", password: "password123")
    end
  end
end
