class CreateSyncLogs < ActiveRecord::Migration[7.2]
  def change
    create_table :sync_logs, id: :uuid do |t|
      t.string :source, limit: 50, null: false

      t.datetime :started_at, null: false
      t.datetime :completed_at

      t.integer :events_fetched, default: 0
      t.integer :events_created, default: 0
      t.integer :events_updated, default: 0
      t.integer :events_failed, default: 0

      t.string :status, limit: 50
      t.text :error_message

      t.timestamps
    end

    add_index :sync_logs, :source
    add_index :sync_logs, :started_at, order: { started_at: :desc }
  end
end
