# The words a commit added where people see them, for drafted posts
# (PostDrafts::SeenWords). None until GitHub's patch is read; an empty list
# when it held none, or the repo is private.
class AddSeenWordsToEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :entries, :seen_words, :jsonb
  end
end
