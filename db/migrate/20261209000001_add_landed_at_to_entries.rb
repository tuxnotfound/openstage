# A commit counts in a draft's period from when it reached the builder's pages
# where it is now (PostDrafts::Offer), not from when it was written: a branch
# merged today brings its work into today's draft. Until now that was the day
# it was written, except for a commit Openstage recorded on its default branch
# more than a day after both that day and its repo's first sync: it was merged
# then.
class AddLandedAtToEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :entries, :landed_at, :datetime
    add_index :entries, %i[user_id landed_at], where: "source = 'github'", name: "index_entries_commits_landed"
    up_only do
      execute "UPDATE entries SET landed_at = occurred_at WHERE source = 'github'"
      execute <<~SQL.squish
        UPDATE entries SET landed_at = entries.created_at FROM github_repos
        WHERE entries.source = 'github' AND entries.branch IS NULL
          AND github_repos.user_id = entries.user_id AND github_repos.full_name = entries.repo_name
          AND entries.created_at > entries.occurred_at + INTERVAL '1 day'
          AND entries.created_at > github_repos.created_at + INTERVAL '1 day'
      SQL
    end
  end
end
