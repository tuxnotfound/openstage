# A project's commits of the last seven days, put into features by the model,
# for the builder to pick which a draft is about; and on each draft, the
# grouping it came from, the features picked and the commits it read.
class CreatePostDraftGroupings < ActiveRecord::Migration[8.1]
  def change
    create_table :post_draft_groupings do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :github_repo, null: false, foreign_key: true
      t.bigint :commit_ids, array: true, null: false, default: []
      t.jsonb :features, null: false, default: []
      t.integer :input_tokens
      t.integer :output_tokens
      t.timestamps
    end
    add_index :post_draft_groupings, %i[user_id github_repo_id created_at], name: "index_post_draft_groupings_on_user_repo_created"

    add_reference :post_drafts, :post_draft_grouping, foreign_key: true
    add_column :post_drafts, :picked, :integer, array: true, null: false, default: []
    add_column :post_drafts, :commit_ids, :bigint, array: true, null: false, default: []
  end
end
