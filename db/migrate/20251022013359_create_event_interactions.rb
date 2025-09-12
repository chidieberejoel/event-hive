class CreateEventInteractions < ActiveRecord::Migration[7.2]
  def change
    create_table :event_interactions, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.references :event, type: :uuid, null: false, foreign_key: { on_delete: :cascade }

      t.string :interaction_type, limit: 50, null: false

      t.timestamps
    end


    add_index :event_interactions, :interaction_type
    add_index :event_interactions,
              [ :user_id, :event_id, :interaction_type ],
              unique: true,
              name: 'index_event_interactions_on_user_event_type'
  end
end
