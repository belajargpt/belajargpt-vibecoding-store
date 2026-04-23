class CreateHooks < ActiveRecord::Migration[8.1]
  def change
    create_table :hooks do |t|
      t.text :hook_formula, null: false
      t.text :description
      t.json :usage_examples
      t.integer :position
      t.boolean :published, null: false, default: true
      t.string :reference_url
      t.references :category, null: false, foreign_key: true

      t.timestamps
    end

    add_index :hooks, :hook_formula, unique: true
    add_index :hooks, :published
  end
end
