class Coupon < ApplicationRecord
  normalizes :code, with: ->(c) { c.to_s.strip.upcase }

  validates :code, presence: true, uniqueness: true
  validates :discount_amount, presence: true, numericality: { greater_than: 0 }

  scope :active, -> { where(active: true) }

  def self.lookup(code)
    return nil if code.blank?
    active.find_by(code: code.to_s.strip.upcase)
  end
end
