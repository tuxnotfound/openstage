# A post Openstage drafted for a builder about one of their projects, when they
# asked (DRAFTED_POSTS_BUILD.md). It goes with the builder and with the
# project; the entry it became can be deleted, and the draft then stays,
# unposted, for the count on /admin.
class CreatePostDrafts < ActiveRecord::Migration[8.1]
  def change
    create_table :post_drafts do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :github_repo, null: false, foreign_key: { on_delete: :cascade }
      t.string :status, null: false
      t.text :text
      t.datetime :period_start, null: false
      t.datetime :period_end, null: false
      t.integer :commits_count, null: false
      t.integer :input_tokens
      t.integer :output_tokens
      t.references :entry, foreign_key: { on_delete: :nullify }
      t.boolean :shared_on_x, null: false, default: false
      t.timestamps
      t.index %i[user_id created_at]
    end
  end
end
