# A project's npm package and its downloads, and its own X account.
# npm_package: the package whose downloads it shows; npm_typed: its builder
# named it, or cleared it, so Openstage stops looking for one; npm_found_at:
# when Openstage last looked in its repo; npm_week_downloads: npm's count for
# the last seven days it has. Each day's count is kept apart, for a chart
# later.
class AddDownloadsAndXToGithubRepos < ActiveRecord::Migration[8.1]
  def change
    add_column :github_repos, :npm_package, :string
    add_column :github_repos, :npm_typed, :boolean, default: false, null: false
    add_column :github_repos, :npm_found_at, :datetime
    add_column :github_repos, :npm_week_downloads, :integer
    add_column :github_repos, :x_username, :string

    create_table :npm_download_days do |t|
      t.references :github_repo, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :day, null: false
      t.integer :downloads, null: false
      t.timestamps
    end
    add_index :npm_download_days, %i[github_repo_id day], unique: true
  end
end
