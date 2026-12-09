# The dashboard's tour shows until its builder ends it, by Skip or by its
# last button (Tours::RecordService). Builders who signed up before it never
# met it on their first dashboard, so theirs reads ended: it is for new
# signups.
class AddTourEndedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :tour_ended_at, :datetime
    up_only { execute "UPDATE users SET tour_ended_at = CURRENT_TIMESTAMP" }
  end
end
