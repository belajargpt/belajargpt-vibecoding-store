require "test_helper"

class HookTest < ActiveSupport::TestCase
  test "valid hook with required fields" do
    hook = Hook.new(hook_formula: "New formula [Var]", category: categories(:edukasi))
    assert hook.valid?
  end

  test "hook_formula presence required" do
    hook = Hook.new(hook_formula: nil, category: categories(:edukasi))
    assert_not hook.valid?
  end

  test "hook_formula must be unique at validation level" do
    Hook.create!(hook_formula: "Unique formula", category: categories(:edukasi))
    dup = Hook.new(hook_formula: "Unique formula", category: categories(:humor))
    assert_not dup.valid?
  end

  test "usage_examples roundtrip: stored and returned as Array of Hash" do
    examples = [{ "topic" => "X" }, { "topic" => "Y" }]
    hook = Hook.create!(hook_formula: "Roundtrip [Topic]", category: categories(:edukasi), usage_examples: examples)
    assert_equal examples, hook.reload.usage_examples
    assert_kind_of Array, hook.usage_examples
    assert_kind_of Hash, hook.usage_examples.first
  end

  test "usage_examples defaults to empty array when nil" do
    hook = Hook.create!(hook_formula: "Empty examples", category: categories(:edukasi))
    assert_equal [], hook.usage_examples
  end

  test "published scope returns only published hooks" do
    assert hooks(:one).published?
    assert_not hooks(:two).published?
    assert_includes Hook.published, hooks(:one)
    assert_not_includes Hook.published, hooks(:two)
  end

  test "belongs_to category required" do
    hook = Hook.new(hook_formula: "Orphan", category: nil)
    assert_not hook.valid?
  end
end
