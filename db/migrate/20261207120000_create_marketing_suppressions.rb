class CreateMarketingSuppressions < ActiveRecord::Migration[8.0]
  def change
    create_table :marketing_suppressions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :phone_digest, null: false
      t.timestamps
    end

    add_index :marketing_suppressions, [ :user_id, :phone_digest ], unique: true
  end
end
