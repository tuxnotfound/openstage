# A link names its builder in whatever case it was typed (User.with_username),
# and claiming a username checks it the same way; with no index both read
# every user.
class AddIndexUsersOnLowerUsername < ActiveRecord::Migration[8.1]
  def change
    add_index :users, "LOWER(username)", name: "index_users_on_lower_username"
  end
end
