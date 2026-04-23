# Idempotent seeder for KumpulanHook content.
# Loads 345 hook formulas across 7 categories from db/seeds/hooks.json.
# Run repeatedly: existing records are upserted by natural key, no duplicates created.

SEED_FILE = Rails.root.join("db/seeds/hooks.json")

abort "Missing seed file: #{SEED_FILE}" unless SEED_FILE.exist?

entries = JSON.parse(SEED_FILE.read)

ActiveRecord::Base.transaction do
  entries.each do |entry|
    category = Category.find_or_create_by!(name: entry["category"])

    hook = Hook.find_or_initialize_by(hook_formula: entry["hook_formula"])
    hook.category        = category
    hook.description     = entry["description"]
    hook.usage_examples  = entry["usage_examples"]
    hook.position        = entry["position"]
    hook.published       = entry["published"]
    hook.reference_url   = entry["reference_url"].presence
    hook.save!
  end
end

puts "Seed complete: #{Hook.count} hooks across #{Category.count} categories"
