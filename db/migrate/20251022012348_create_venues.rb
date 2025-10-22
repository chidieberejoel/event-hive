class CreateVenues < ActiveRecord::Migration[7.2]
  def change
    create_table :venues, id: :uuid do |t|
      t.string :name, null: false
      t.string :slug
      t.text :description

      t.text :address, null: false
      t.string :city, limit: 100
      t.string :state, limit: 100
      t.string :country, limit: 100
      t.string :postal_code, limit: 20
      t.geography :coordinates, limit: { srid: 4326, type: 'point' }

      t.string :venue_type, limit: 50
      t.integer :capacity
      t.jsonb :amenities, default: {}

      t.text :website
      t.string :phone, limit: 50

      t.integer :events_count, default: 0

      t.timestamps
    end

    add_index :venues, :slug, unique: true
    add_index :venues, :coordinates, using: :gist
    add_index :venues, :city
  end
end
