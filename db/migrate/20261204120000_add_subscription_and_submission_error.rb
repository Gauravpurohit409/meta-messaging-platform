class AddSubscriptionAndSubmissionError < ActiveRecord::Migration[8.0]
  def up
    add_column :whatsapp_accounts, :subscribed_at, :datetime
    add_column :templates, :submission_error, :text

    execute <<~SQL.squish
      UPDATE whatsapp_accounts
      SET subscribed_at = connected_at
      WHERE demo_mode = FALSE AND connected_at IS NOT NULL
    SQL
  end

  def down
    remove_column :templates, :submission_error
    remove_column :whatsapp_accounts, :subscribed_at
  end
end
