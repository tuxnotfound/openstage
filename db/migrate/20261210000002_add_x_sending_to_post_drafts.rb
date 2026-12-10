# Post to X, checked on X: when the builder pressed it, the entry as it stood
# in the box then (PostDrafts::SendToXService), and the post on X once found
# (PostDrafts::FindOnXService).
class AddXSendingToPostDrafts < ActiveRecord::Migration[8.1]
  def change
    add_column :post_drafts, :x_sent_at, :datetime
    add_column :post_drafts, :x_sent, :jsonb
    add_column :post_drafts, :x_post_url, :string
  end
end
