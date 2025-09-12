# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2025_10_22_132919) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pgcrypto"
  enable_extension "plpgsql"
  enable_extension "postgis"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "event_interactions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "event_id", null: false
    t.string "interaction_type", limit: 50, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_event_interactions_on_event_id"
    t.index ["interaction_type"], name: "index_event_interactions_on_interaction_type"
    t.index ["user_id", "event_id", "interaction_type"], name: "index_event_interactions_on_user_event_type", unique: true
    t.index ["user_id"], name: "index_event_interactions_on_user_id"
  end

  create_table "events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "title", limit: 255, null: false
    t.text "description"
    t.string "slug", limit: 255
    t.datetime "start_time", null: false
    t.datetime "end_time"
    t.string "timezone", limit: 100
    t.string "location_name", limit: 255
    t.text "address"
    t.geometry "coordinates", limit: {:srid=>4326, :type=>"st_point"}
    t.uuid "venue_id"
    t.string "external_id", limit: 255
    t.string "source", limit: 50, null: false
    t.text "external_url"
    t.string "category", limit: 100
    t.string "tags", default: [], array: true
    t.jsonb "ai_generated_tags", default: []
    t.text "ai_summary"
    t.datetime "ai_enriched_at"
    t.string "price_range", limit: 50
    t.text "ticket_url"
    t.integer "capacity"
    t.boolean "is_virtual", default: false
    t.string "status", limit: 50, default: "published"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "interaction_count", default: 0
    t.index ["ai_generated_tags"], name: "index_events_on_ai_generated_tags", using: :gin
    t.index ["category"], name: "index_events_on_category"
    t.index ["coordinates"], name: "index_events_on_coordinates", using: :gist
    t.index ["external_id", "source"], name: "index_events_on_external_source", unique: true
    t.index ["slug"], name: "index_events_on_slug", unique: true
    t.index ["start_time", "category", "status"], name: "index_events_on_start_time_and_category_and_status"
    t.index ["start_time"], name: "index_events_on_start_time"
    t.index ["tags"], name: "index_events_on_tags", using: :gin
    t.index ["venue_id"], name: "index_events_on_venue_id"
  end

  create_table "sync_logs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "source", limit: 50, null: false
    t.datetime "started_at", null: false
    t.datetime "completed_at"
    t.integer "events_fetched", default: 0
    t.integer "events_created", default: 0
    t.integer "events_updated", default: 0
    t.integer "events_failed", default: 0
    t.string "status", limit: 50
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source"], name: "index_sync_logs_on_source"
    t.index ["started_at"], name: "index_sync_logs_on_started_at", order: :desc
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "email", limit: 255, null: false
    t.string "encrypted_password", limit: 255
    t.string "name", limit: 255
    t.text "bio"
    t.string "preferred_categories", default: [], array: true
    t.integer "preferred_radius_km", default: 25
    t.geometry "home_coordinates", limit: {:srid=>4326, :type=>"st_point"}
    t.boolean "email_notifications", default: true
    t.string "notification_frequency", limit: 50, default: "weekly"
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["home_coordinates"], name: "index_users_on_home_coordinates", using: :gist
  end

  create_table "venues", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "slug"
    t.text "description"
    t.text "address", null: false
    t.string "city", limit: 100
    t.string "state", limit: 100
    t.string "country", limit: 100
    t.string "postal_code", limit: 20
    t.geometry "coordinates", limit: {:srid=>4326, :type=>"st_point"}
    t.string "venue_type", limit: 50
    t.integer "capacity"
    t.jsonb "amenities", default: {}
    t.text "website"
    t.string "phone", limit: 50
    t.integer "events_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["city"], name: "index_venues_on_city"
    t.index ["coordinates"], name: "index_venues_on_coordinates", using: :gist
    t.index ["slug"], name: "index_venues_on_slug", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "event_interactions", "events", on_delete: :cascade
  add_foreign_key "event_interactions", "users", on_delete: :cascade
  add_foreign_key "events", "venues"
end
