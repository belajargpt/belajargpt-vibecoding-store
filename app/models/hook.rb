class Hook < ApplicationRecord
  belongs_to :category

  validates :hook_formula, presence: true, uniqueness: true

  scope :published, -> { where(published: true) }

  def usage_examples
    super || []
  end
end
