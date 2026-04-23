class AddMayarPaymentLinkToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :mayar_payment_link, :string
  end
end
