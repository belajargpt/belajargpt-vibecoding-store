require "test_helper"

class CategoryTest < ActiveSupport::TestCase
  test "valid with name" do
    assert Category.new(name: "Motivasi").valid?
  end

  test "name presence required" do
    cat = Category.new(name: nil)
    assert_not cat.valid?
  end

  test "name uniqueness enforced" do
    Category.create!(name: "Unique Cat")
    assert_not Category.new(name: "Unique Cat").valid?
  end

  test "slug auto-generated from name" do
    cat = Category.create!(name: "Dua Kata Test")
    assert_equal "dua-kata-test", cat.slug
  end

  test "hooks ordered by position" do
    cat = categories(:edukasi)
    Hook.create!(hook_formula: "A position 3", category: cat, position: 3)
    Hook.create!(hook_formula: "B position 1", category: cat, position: 1)
    Hook.create!(hook_formula: "C position 2", category: cat, position: 2)
    positions = cat.hooks.pluck(:position)
    assert_equal positions.sort, positions
  end

  test "destroying category destroys its hooks" do
    cat = Category.create!(name: "Disposable")
    Hook.create!(hook_formula: "Will be destroyed", category: cat)
    assert_difference -> { Hook.count }, -1 do
      cat.destroy
    end
  end
end
