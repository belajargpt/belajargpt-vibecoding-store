class CreateCoupons < ActiveRecord::Migration[8.1]
  def change
    create_table :coupons do |t|
      t.string :code, null: false
      t.integer :discount_amount, null: false
      t.boolean :active, null: false, default: true

      t.timestamps
    end
    add_index :coupons, :code, unique: true
  end
end
