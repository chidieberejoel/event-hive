class CreateUsers < ActiveRecord::Migration[7.2]
  def change
    create_table :users, id: :uuid do |t|
      t.string :email, limit: 255, null: false
      t.string :encrypted_password, limit: 255

      t.string :name, limit: 255
      t.text :bio

      t.string :preferred_categories, array: true, default: []
      t.integer :preferred_radius_km, default: 25
      t.geography :home_coordinates, limit: { srid: 4326, type: "point" }

      t.boolean :email_notifications, default: true
      t.string :notification_frequency, limit: 50, default: "weekly"

      t.datetime :last_sign_in_at

      t.timestamps
    end

    add_index :users, :email, unique: true
    add_index :users, :home_coordinates, using: :gist
  end
end
