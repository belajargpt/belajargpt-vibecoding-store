class AddPaymentFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :paid_at, :datetime
    add_column :users, :mayar_transaction_id, :string
    add_index :users, :mayar_transaction_id, unique: true
  end
end
