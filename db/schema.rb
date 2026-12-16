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

ActiveRecord::Schema[8.1].define(version: 2026_12_16_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "badge_impressions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "kind", null: false
    t.datetime "viewed_at", null: false
    t.string "referrer"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "kind", "viewed_at"], name: "index_badge_impressions_on_user_id_and_kind_and_viewed_at"
    t.index ["user_id"], name: "index_badge_impressions_on_user_id"
  end

  create_table "dismissed_commits", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "sha", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "sha"], name: "index_dismissed_commits_on_user_id_and_sha", unique: true
  end

  create_table "entries", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "entry_type", null: false
    t.string "source", null: false
    t.string "title", null: false
    t.text "body"
    t.string "url"
    t.datetime "occurred_at", null: false
    t.boolean "hidden", default: false, null: false
    t.string "external_id"
    t.string "repo_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "pinned", default: false, null: false
    t.string "visibility", default: "public", null: false
    t.integer "additions"
    t.integer "deletions"
    t.integer "files_changed"
    t.jsonb "languages"
    t.datetime "stats_fetched_at"
    t.string "branch"
    t.boolean "no_project", default: false, null: false
    t.datetime "landed_at"
    t.jsonb "seen_words"
    t.index ["occurred_at"], name: "index_entries_feed", where: "((hidden = false) AND ((visibility)::text = 'public'::text))"
    t.index ["occurred_at"], name: "index_entries_feed_highlights", where: "((hidden = false) AND ((visibility)::text = 'public'::text) AND (NOT (((source)::text = 'github'::text) AND ((entry_type)::text = 'shipped'::text))))"
    t.index ["repo_name", "user_id"], name: "index_entries_on_repo_name_and_user_id"
    t.index ["user_id", "external_id"], name: "index_entries_on_user_id_and_external_id", unique: true
    t.index ["user_id", "landed_at"], name: "index_entries_commits_landed", where: "((source)::text = 'github'::text)"
    t.index ["user_id", "occurred_at"], name: "index_entries_logged_by_user", where: "(NOT (((source)::text = 'github'::text) AND ((entry_type)::text = 'shipped'::text)))"
    t.index ["user_id", "occurred_at"], name: "index_entries_on_user_id_and_occurred_at"
    t.index ["user_id", "pinned"], name: "index_entries_on_user_id_and_pinned"
    t.index ["user_id"], name: "index_entries_on_user_id"
  end

  create_table "entry_click_days", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "entry_id", null: false
    t.date "day", null: false
    t.integer "clicks", default: 0, null: false
    t.index ["entry_id", "day"], name: "index_entry_click_days_on_entry_id_and_day", unique: true
    t.index ["user_id", "day"], name: "index_entry_click_days_on_user_id_and_day"
  end

  create_table "entry_clicks", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "entry_id", null: false
    t.datetime "clicked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["entry_id", "clicked_at"], name: "index_entry_clicks_on_entry_id_and_clicked_at"
    t.index ["entry_id"], name: "index_entry_clicks_on_entry_id"
    t.index ["user_id", "clicked_at"], name: "index_entry_clicks_on_user_id_and_clicked_at"
    t.index ["user_id"], name: "index_entry_clicks_on_user_id"
  end

  create_table "events", force: :cascade do |t|
    t.bigint "user_id"
    t.string "name", null: false
    t.string "detail", default: "", null: false
    t.date "day", null: false
    t.datetime "created_at", null: false
    t.index ["name", "day"], name: "index_events_on_name_and_day"
    t.index ["user_id", "name", "detail", "day"], name: "index_events_once_per_user_per_day", unique: true
    t.index ["user_id"], name: "index_events_on_user_id"
  end

  create_table "exchange_rates", force: :cascade do |t|
    t.string "currency", null: false
    t.date "day", null: false
    t.decimal "per_euro", precision: 18, scale: 6, null: false
    t.index ["currency", "day"], name: "index_exchange_rates_on_currency_and_day", unique: true
  end

  create_table "github_activities", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "github_repo_id", null: false
    t.string "kind", null: false
    t.bigint "external_id", null: false
    t.datetime "occurred_at", null: false
    t.string "title"
    t.string "environment"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["github_repo_id", "kind", "external_id"], name: "index_github_activities_once", unique: true
    t.index ["user_id", "kind", "occurred_at"], name: "index_github_activities_on_user_kind_time"
  end

  create_table "github_repo_star_counts", force: :cascade do |t|
    t.bigint "github_repo_id", null: false
    t.date "recorded_on", null: false
    t.integer "stars", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["github_repo_id", "recorded_on"], name: "index_star_counts_on_repo_and_day", unique: true
  end

  create_table "github_repos", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "github_repo_id", null: false
    t.string "name", null: false
    t.string "full_name", null: false
    t.text "description"
    t.string "url"
    t.boolean "included", default: true, null: false
    t.string "default_branch"
    t.datetime "last_synced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "private_repo", default: false, null: false
    t.boolean "included_chosen", default: false, null: false
    t.integer "stars_count"
    t.jsonb "branch_heads", default: {}, null: false
    t.string "homepage"
    t.boolean "archived", default: false, null: false
    t.string "readme_line"
    t.string "preview_image_url"
    t.datetime "described_at"
    t.text "description_edit"
    t.string "website_edit"
    t.string "image_edit"
    t.string "site_source"
    t.string "site_token"
    t.datetime "site_first_visit_at"
    t.jsonb "hidden_numbers", default: [], null: false
    t.datetime "site_set_up_at"
    t.datetime "revenue_set_up_at"
    t.boolean "pinned", default: false, null: false
    t.integer "pin_position"
    t.string "npm_package"
    t.boolean "npm_typed", default: false, null: false
    t.datetime "npm_found_at"
    t.integer "npm_week_downloads"
    t.string "x_username"
    t.index ["site_token"], name: "index_github_repos_on_site_token", unique: true
    t.index ["user_id", "github_repo_id"], name: "index_github_repos_on_user_id_and_github_repo_id", unique: true
    t.index ["user_id"], name: "index_github_repos_on_user_id"
  end

  create_table "npm_download_days", force: :cascade do |t|
    t.bigint "github_repo_id", null: false
    t.date "day", null: false
    t.integer "downloads", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["github_repo_id", "day"], name: "index_npm_download_days_on_github_repo_id_and_day", unique: true
  end

  create_table "page_counts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "page", null: false
    t.string "kind", null: false
    t.date "day", null: false
    t.string "value", null: false
    t.integer "count", default: 0, null: false
    t.index ["user_id", "kind", "day", "page", "value"], name: "index_page_counts_once_a_day", unique: true
  end

  create_table "page_days", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "page", null: false
    t.date "day", null: false
    t.integer "views", default: 0, null: false
    t.integer "visitors", default: 0, null: false
    t.index ["user_id", "day", "page"], name: "index_page_days_on_user_id_and_day_and_page", unique: true
  end

  create_table "post_draft_groupings", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "github_repo_id", null: false
    t.bigint "commit_ids", default: [], null: false, array: true
    t.jsonb "features", default: [], null: false
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["github_repo_id"], name: "index_post_draft_groupings_on_github_repo_id"
    t.index ["user_id", "github_repo_id", "created_at"], name: "index_post_draft_groupings_on_user_repo_created"
  end

  create_table "post_drafts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "github_repo_id", null: false
    t.string "status", null: false
    t.text "text"
    t.datetime "period_start", null: false
    t.datetime "period_end", null: false
    t.integer "commits_count", null: false
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.bigint "entry_id"
    t.boolean "shared_on_x", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "post_draft_grouping_id"
    t.integer "picked", default: [], null: false, array: true
    t.bigint "commit_ids", default: [], null: false, array: true
    t.index ["entry_id"], name: "index_post_drafts_on_entry_id"
    t.index ["github_repo_id"], name: "index_post_drafts_on_github_repo_id"
    t.index ["post_draft_grouping_id"], name: "index_post_drafts_on_post_draft_grouping_id"
    t.index ["user_id", "created_at"], name: "index_post_drafts_on_user_id_and_created_at"
  end

  create_table "profile_views", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.datetime "viewed_at", null: false
    t.string "referrer"
    t.string "ip_hash"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "country"
    t.uuid "visitor"
    t.index ["user_id", "country"], name: "index_profile_views_on_user_id_and_country"
    t.index ["user_id", "viewed_at"], name: "index_profile_views_on_user_id_and_viewed_at"
    t.index ["user_id"], name: "index_profile_views_on_user_id"
    t.index ["viewed_at"], name: "index_profile_views_holding_a_hash", where: "(ip_hash IS NOT NULL)"
  end

  create_table "project_clicks", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "repo_name", null: false
    t.string "kind", null: false
    t.datetime "clicked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "clicked_at"], name: "index_project_clicks_on_user_id_and_clicked_at"
    t.index ["user_id", "repo_name", "clicked_at"], name: "index_project_clicks_on_user_id_and_repo_name_and_clicked_at"
  end

  create_table "project_views", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "repo_name", null: false
    t.datetime "viewed_at", null: false
    t.string "referrer"
    t.string "ip_hash"
    t.string "country"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "visitor"
    t.index ["user_id", "repo_name", "viewed_at"], name: "index_project_views_on_user_id_and_repo_name_and_viewed_at"
    t.index ["user_id", "viewed_at"], name: "index_project_views_on_user_id_and_viewed_at"
    t.index ["viewed_at"], name: "index_project_views_holding_a_hash", where: "(ip_hash IS NOT NULL)"
  end

  create_table "revenue_accounts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "provider", null: false
    t.text "api_key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "products_read_at"
    t.datetime "read_at"
    t.datetime "refused_at"
    t.date "read_through"
    t.index ["user_id", "provider"], name: "index_revenue_accounts_on_user_id_and_provider", unique: true
  end

  create_table "revenue_customer_days", force: :cascade do |t|
    t.bigint "revenue_account_id", null: false
    t.date "day", null: false
    t.bigint "product_ids", null: false, array: true
    t.integer "customers", null: false
    t.index ["revenue_account_id", "day", "product_ids"], name: "idx_on_revenue_account_id_day_product_ids_5d3d4834ac", unique: true
  end

  create_table "revenue_days", force: :cascade do |t|
    t.bigint "revenue_product_id", null: false
    t.date "day", null: false
    t.string "currency", null: false
    t.bigint "mrr", null: false
    t.integer "subscriptions", null: false
    t.index ["revenue_product_id", "day", "currency"], name: "index_revenue_days_on_revenue_product_id_and_day_and_currency", unique: true
  end

  create_table "revenue_products", force: :cascade do |t|
    t.bigint "revenue_account_id", null: false
    t.bigint "github_repo_id"
    t.string "external_id", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["github_repo_id"], name: "index_revenue_products_on_github_repo_id"
    t.index ["revenue_account_id", "external_id"], name: "index_revenue_products_on_revenue_account_id_and_external_id", unique: true
  end

  create_table "site_visit_counts", force: :cascade do |t|
    t.bigint "github_repo_id", null: false
    t.string "kind", null: false
    t.date "day", null: false
    t.string "value", null: false
    t.integer "count", default: 0, null: false
    t.index ["github_repo_id", "kind", "day", "value"], name: "index_site_visit_counts_once_a_day", unique: true
  end

  create_table "site_visit_days", force: :cascade do |t|
    t.bigint "github_repo_id", null: false
    t.date "day", null: false
    t.integer "visits", default: 0, null: false
    t.integer "visitors", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["github_repo_id", "day"], name: "index_site_visit_days_on_github_repo_id_and_day", unique: true
  end

  create_table "site_visitors", force: :cascade do |t|
    t.bigint "github_repo_id", null: false
    t.date "day", null: false
    t.string "visitor_hash", null: false
    t.integer "hits", default: 1, null: false
    t.integer "loads", default: 0, null: false
    t.index ["day"], name: "index_site_visitors_on_day"
    t.index ["github_repo_id", "day", "visitor_hash"], name: "index_site_visitors_once_a_day", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "email", null: false
    t.string "token", null: false
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "digest_sent_at"
    t.bigint "github_repo_id"
    t.index ["github_repo_id", "email"], name: "index_subscriptions_on_github_repo_id_and_email", unique: true, where: "(github_repo_id IS NOT NULL)"
    t.index ["token"], name: "index_subscriptions_on_token", unique: true
    t.index ["user_id", "email"], name: "index_subscriptions_on_user_id_and_email", unique: true, where: "(github_repo_id IS NULL)"
    t.index ["user_id"], name: "index_subscriptions_on_user_id"
  end

  create_table "sync_logs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "source", null: false
    t.string "status", null: false
    t.integer "entries_added", default: 0, null: false
    t.text "error_message"
    t.datetime "ran_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "source", "ran_at"], name: "index_sync_logs_on_user_source_ran_at"
    t.index ["user_id"], name: "index_sync_logs_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "github_uid"
    t.string "github_username"
    t.string "github_access_token"
    t.string "username"
    t.string "display_name"
    t.text "bio"
    t.string "avatar_url"
    t.string "website_url"
    t.date "building_since"
    t.datetime "username_changed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.boolean "pro", default: false, null: false
    t.string "stripe_customer_id"
    t.string "stripe_subscription_id"
    t.datetime "pro_since"
    t.string "email"
    t.string "signup_ref"
    t.string "github_token_scopes"
    t.bigint "github_installation_id"
    t.boolean "weekly_email", default: true, null: false
    t.datetime "weekly_email_sent_at"
    t.boolean "internal", default: false, null: false
    t.boolean "branch_commits", default: true, null: false
    t.boolean "shipped_list", default: true, null: false
    t.string "time_zone"
    t.string "x_username"
    t.boolean "show_email", default: false, null: false
    t.boolean "show_x_username", default: false, null: false
    t.datetime "rolled_up_to"
    t.string "rolled_up_zone"
    t.datetime "tour_ended_at"
    t.string "x_user_id"
    t.datetime "x_connected_at"
    t.index "lower((username)::text)", name: "index_users_on_lower_username"
    t.index ["github_uid"], name: "index_users_on_github_uid", unique: true
    t.index ["signup_ref"], name: "index_users_on_signup_ref"
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  create_table "week_cards", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.date "week_start", null: false
    t.string "style", default: "changelog", null: false
    t.string "layout", default: "week", null: false
    t.jsonb "hidden_sections", default: [], null: false
    t.jsonb "hidden_projects", default: [], null: false
    t.jsonb "headlines", default: {}, null: false
    t.text "post_text"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "theme", default: "light", null: false
    t.string "next_goal"
    t.string "time_zone"
    t.index ["user_id", "week_start"], name: "index_week_cards_on_user_id_and_week_start", unique: true
  end

  create_table "x_sends", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "post_draft_id"
    t.bigint "entry_id"
    t.jsonb "fields", default: {}, null: false
    t.datetime "sent_at", null: false
    t.string "post_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["entry_id"], name: "index_x_sends_on_entry_id"
    t.index ["post_draft_id"], name: "index_x_sends_on_post_draft_id", unique: true
    t.index ["user_id"], name: "index_x_sends_on_user_id"
  end

  add_foreign_key "badge_impressions", "users"
  add_foreign_key "dismissed_commits", "users", on_delete: :cascade
  add_foreign_key "entries", "users"
  add_foreign_key "entry_click_days", "entries", on_delete: :cascade
  add_foreign_key "entry_click_days", "users", on_delete: :cascade
  add_foreign_key "entry_clicks", "entries"
  add_foreign_key "entry_clicks", "users"
  add_foreign_key "events", "users"
  add_foreign_key "github_activities", "github_repos", on_delete: :cascade
  add_foreign_key "github_activities", "users", on_delete: :cascade
  add_foreign_key "github_repo_star_counts", "github_repos", on_delete: :cascade
  add_foreign_key "github_repos", "users"
  add_foreign_key "npm_download_days", "github_repos", on_delete: :cascade
  add_foreign_key "page_counts", "users", on_delete: :cascade
  add_foreign_key "page_days", "users", on_delete: :cascade
  add_foreign_key "post_draft_groupings", "github_repos"
  add_foreign_key "post_draft_groupings", "users"
  add_foreign_key "post_drafts", "entries", on_delete: :nullify
  add_foreign_key "post_drafts", "github_repos", on_delete: :cascade
  add_foreign_key "post_drafts", "post_draft_groupings"
  add_foreign_key "post_drafts", "users", on_delete: :cascade
  add_foreign_key "profile_views", "users"
  add_foreign_key "project_clicks", "users", on_delete: :cascade
  add_foreign_key "project_views", "users", on_delete: :cascade
  add_foreign_key "revenue_accounts", "users", on_delete: :cascade
  add_foreign_key "revenue_customer_days", "revenue_accounts", on_delete: :cascade
  add_foreign_key "revenue_days", "revenue_products", on_delete: :cascade
  add_foreign_key "revenue_products", "github_repos", on_delete: :nullify
  add_foreign_key "revenue_products", "revenue_accounts", on_delete: :cascade
  add_foreign_key "site_visit_counts", "github_repos", on_delete: :cascade
  add_foreign_key "site_visit_days", "github_repos", on_delete: :cascade
  add_foreign_key "site_visitors", "github_repos", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "subscriptions", "github_repos", on_delete: :cascade
  add_foreign_key "subscriptions", "users"
  add_foreign_key "sync_logs", "users"
  add_foreign_key "week_cards", "users", on_delete: :cascade
  add_foreign_key "x_sends", "entries", on_delete: :cascade
  add_foreign_key "x_sends", "post_drafts", on_delete: :cascade
  add_foreign_key "x_sends", "users", on_delete: :cascade
end
