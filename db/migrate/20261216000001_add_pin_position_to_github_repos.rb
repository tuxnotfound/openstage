# Where a pinned project stands among the pinned ones on its builder's stage,
# 0 first, set by dragging it on the dashboard. Projects pinned before keep
# the order they had: their commits, most first.
class AddPinPositionToGithubRepos < ActiveRecord::Migration[8.1]
  def up
    add_column :github_repos, :pin_position, :integer
    execute <<~SQL
      UPDATE github_repos SET pin_position = ranked.position
      FROM (
        SELECT github_repos.id, ROW_NUMBER() OVER (
          PARTITION BY github_repos.user_id
          ORDER BY (SELECT COUNT(*) FROM entries WHERE entries.user_id = github_repos.user_id
                      AND entries.repo_name = github_repos.full_name AND entries.source = 'github' AND entries.entry_type = 'shipped') DESC,
                   github_repos.full_name
        ) - 1 AS position
        FROM github_repos WHERE github_repos.pinned
      ) ranked
      WHERE github_repos.id = ranked.id
    SQL
  end

  def down
    remove_column :github_repos, :pin_position
  end
end
