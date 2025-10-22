class CreateEvents < ActiveRecord::Migration[7.2]
  def change
    create_table :events, id: :uuid do |t|
      t.string :title, limit: 255, null: false
      t.text :description
      t.string :slug, limit: 255

      t.datetime :start_time, null: false
      t.datetime :end_time
      t.string :timezone, limit: 100

      t.string :location_name, limit: 255
      t.text :address
      t.geography :coordinates, limit: { srid: 4326, type: 'point' }
      t.references :venue, type: :uuid, foreign_key: true

      t.string :external_id, limit: 255
      t.string :source, limit: 50, null: false
      t.text :external_url

      t.string :category, limit: 100
      t.string :tags, array: true, default: []

      t.jsonb :ai_generated_tags, default: []
      t.text :ai_summary
      t.datetime :ai_enriched_at

      t.string :price_range, limit: 50
      t.text :ticket_url
      t.integer :capacity
      t.boolean :is_virtual, default: false

      t.string :status, limit: 50, default: 'published'

      t.timestamps
    end

    add_index :events, :slug, unique: true
    add_index :events, :coordinates, using: :gist
    add_index :events, :start_time
    add_index :events, :category
    add_index :events, :tags, using: :gin
    add_index :events, :ai_generated_tags, using: :gin
    add_index :events, [:start_time, :category, :status]
    add_index :events, [:external_id, :source], unique: true, name: 'index_events_on_external_source'
  end
end
