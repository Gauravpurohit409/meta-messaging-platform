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

ActiveRecord::Schema[8.0].define(version: 2026_12_07_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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

  create_table "campaign_recipients", force: :cascade do |t|
    t.bigint "campaign_id", null: false
    t.string "phone_number", null: false
    t.jsonb "parameters", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.string "message_id"
    t.string "error_code"
    t.text "error_message"
    t.datetime "sent_at"
    t.datetime "delivered_at"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "variant"
    t.index ["campaign_id", "phone_number"], name: "index_campaign_recipients_on_campaign_id_and_phone_number", unique: true
    t.index ["campaign_id"], name: "index_campaign_recipients_on_campaign_id"
    t.index ["message_id"], name: "index_campaign_recipients_on_message_id"
  end

  create_table "campaigns", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "template_id", null: false
    t.string "name", null: false
    t.string "status", default: "draft", null: false
    t.jsonb "default_parameters", default: {}, null: false
    t.text "failure_reason"
    t.datetime "scheduled_at"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.integer "total_recipients", default: 0, null: false
    t.integer "sent_count", default: 0, null: false
    t.integer "delivered_count", default: 0, null: false
    t.integer "read_count", default: 0, null: false
    t.integer "failed_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "variant_template_id"
    t.string "media_url"
    t.index ["status"], name: "index_campaigns_on_status"
    t.index ["template_id"], name: "index_campaigns_on_template_id"
    t.index ["user_id"], name: "index_campaigns_on_user_id"
    t.index ["variant_template_id"], name: "index_campaigns_on_variant_template_id"
  end

  create_table "consents", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "phone_number", null: false
    t.string "source", null: false
    t.text "wording", null: false
    t.datetime "consented_at", null: false
    t.datetime "revoked_at"
    t.string "revoked_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "phone_number"], name: "index_consents_on_user_id_and_phone_number", unique: true
    t.index ["user_id"], name: "index_consents_on_user_id"
  end

  create_table "data_deletion_requests", force: :cascade do |t|
    t.string "confirmation_code", null: false
    t.string "meta_user_id"
    t.string "status", default: "completed", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["confirmation_code"], name: "index_data_deletion_requests_on_confirmation_code", unique: true
  end

  create_table "inbound_messages", force: :cascade do |t|
    t.bigint "whatsapp_account_id", null: false
    t.string "wa_message_id", null: false
    t.string "from_number", null: false
    t.string "message_type", default: "text", null: false
    t.text "body"
    t.datetime "received_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["wa_message_id"], name: "index_inbound_messages_on_wa_message_id", unique: true
    t.index ["whatsapp_account_id", "received_at"], name: "index_inbound_messages_on_whatsapp_account_id_and_received_at"
    t.index ["whatsapp_account_id"], name: "index_inbound_messages_on_whatsapp_account_id"
  end

  create_table "marketing_suppressions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "phone_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "phone_digest"], name: "index_marketing_suppressions_on_user_id_and_phone_digest", unique: true
    t.index ["user_id"], name: "index_marketing_suppressions_on_user_id"
  end

  create_table "templates", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "meta_template_id"
    t.string "name", null: false
    t.string "language", default: "en_US", null: false
    t.string "category", default: "UTILITY", null: false
    t.string "status", default: "draft", null: false
    t.string "header_text"
    t.text "body", null: false
    t.string "footer_text"
    t.jsonb "buttons", default: [], null: false
    t.jsonb "example_values", default: {}, null: false
    t.text "rejection_reason"
    t.datetime "submitted_at"
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "template_type", default: "TEXT", null: false
    t.string "header_format"
    t.string "sample_media_url"
    t.text "submission_error"
    t.index ["meta_template_id"], name: "index_templates_on_meta_template_id"
    t.index ["status"], name: "index_templates_on_status"
    t.index ["template_type"], name: "index_templates_on_template_type"
    t.index ["user_id", "name", "language"], name: "index_templates_on_user_id_and_name_and_language", unique: true
    t.index ["user_id"], name: "index_templates_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "name", null: false
    t.string "company"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.string "unconfirmed_email"
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
  end

  create_table "webhook_events", force: :cascade do |t|
    t.string "event_type", null: false
    t.jsonb "payload", default: {}, null: false
    t.boolean "processed", default: false, null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "whatsapp_accounts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "waba_id"
    t.string "phone_number_id"
    t.text "access_token"
    t.string "verify_token", null: false
    t.string "display_phone"
    t.boolean "demo_mode", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "business_name"
    t.string "quality_rating"
    t.string "messaging_limit"
    t.string "pin_phone_number_id"
    t.text "registration_pin"
    t.text "policy_notice"
    t.datetime "connected_at"
    t.boolean "restricted", default: false, null: false
    t.boolean "reconnect_required", default: false, null: false
    t.datetime "subscribed_at"
    t.index ["phone_number_id"], name: "index_whatsapp_accounts_on_phone_number_id", unique: true
    t.index ["user_id"], name: "index_whatsapp_accounts_on_user_id", unique: true
    t.index ["waba_id"], name: "index_whatsapp_accounts_on_waba_id", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "campaign_recipients", "campaigns"
  add_foreign_key "campaigns", "templates"
  add_foreign_key "campaigns", "templates", column: "variant_template_id"
  add_foreign_key "campaigns", "users"
  add_foreign_key "consents", "users"
  add_foreign_key "inbound_messages", "whatsapp_accounts"
  add_foreign_key "marketing_suppressions", "users"
  add_foreign_key "templates", "users"
  add_foreign_key "whatsapp_accounts", "users"
end
