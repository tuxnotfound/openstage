# Post to X, from a draft or from an entry typed in the box, keeps what it
# sent in a table of its own, so both wait for the post on X the same way.
# What a draft sent so far moves there, under the entry form's names.
class CreateXSends < ActiveRecord::Migration[8.1]
  def change
    create_table :x_sends do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :post_draft, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :entry, foreign_key: { on_delete: :cascade }
      t.jsonb :fields, null: false, default: {}
      t.datetime :sent_at, null: false
      t.string :post_url
      t.timestamps
    end

    reversible { |direction| direction.up { move_draft_sends } }

    remove_column :post_drafts, :x_sent_at, :datetime
    remove_column :post_drafts, :x_sent, :jsonb
    remove_column :post_drafts, :x_post_url, :string
  end

  private

  def move_draft_sends
    execute <<~SQL.squish
      INSERT INTO x_sends (user_id, post_draft_id, entry_id, fields, sent_at, post_url, created_at, updated_at)
      SELECT user_id, id, entry_id,
             jsonb_build_object('entry_type', x_sent->'kind', 'post', x_sent->'post', 'url', x_sent->'link',
                                'repo_name', x_sent->'project', 'occurred_at', x_sent->'occurred_at'),
             x_sent_at, x_post_url, x_sent_at, x_sent_at
      FROM post_drafts WHERE x_sent_at IS NOT NULL
    SQL
  end
end
