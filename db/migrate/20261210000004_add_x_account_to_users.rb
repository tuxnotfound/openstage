# The X account a builder let Openstage read on X's own page, the first time
# they pressed Post to X: X's id for it, and when. Its username is the
# builder's X username, which Post to X looks for the post under.
class AddXAccountToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :x_user_id, :string
    add_column :users, :x_connected_at, :datetime
  end
end
