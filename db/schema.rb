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

ActiveRecord::Schema[8.1].define(version: 2026_12_12_150000) do
  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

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

  create_table "item_media", force: :cascade do |t|
    t.integer "media_id", null: false
    t.string "item_type", null: false
    t.integer "item_id", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_type", "item_id", "position"], name: "index_item_media_on_item_type_and_item_id_and_position", unique: true
    t.index ["media_id", "item_type", "item_id"], name: "index_item_media_on_media_id_and_item_type_and_item_id", unique: true
  end

  create_table "media", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "nodes", force: :cascade do |t|
    t.string "type", null: false
    t.string "title"
    t.string "slug", null: false
    t.string "materialized_path", null: false
    t.integer "parent_id"
    t.integer "lft", null: false
    t.integer "rgt", null: false
    t.integer "position", null: false
    t.boolean "published"
    t.boolean "hide_from_index"
    t.string "password"
    t.string "format_key"
    t.json "format_options", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.json "custom_data", default: {}, null: false
    t.integer "media_count", default: 0, null: false
    t.index ["lft"], name: "index_nodes_on_lft"
    t.index ["materialized_path"], name: "index_nodes_on_materialized_path", unique: true
    t.index ["parent_id"], name: "index_nodes_on_parent_id"
    t.index ["position"], name: "index_nodes_on_position", unique: true
    t.index ["rgt"], name: "index_nodes_on_rgt"
    t.index ["type"], name: "index_nodes_on_type"
  end

  create_table "settings", force: :cascade do |t|
    t.string "title"
    t.json "custom", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "home_resource_type"
    t.integer "home_resource_id"
    t.boolean "private_site", default: false, null: false
    t.index ["home_resource_type", "home_resource_id"], name: "index_settings_on_home_resource"
    t.check_constraint "id = 1", name: "settings_singleton"
  end

  create_table "templates", force: :cascade do |t|
    t.string "name", null: false
    t.text "layout", default: "", null: false
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_templates_on_single_active", unique: true, where: "active"
    t.index ["name"], name: "index_templates_on_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "encrypted_password", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "remember_created_at"
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "item_media", "media"
end
