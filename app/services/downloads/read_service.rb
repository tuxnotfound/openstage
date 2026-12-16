module Downloads
  # Reads a project's npm downloads: each day's into NpmDownloadDay, the last
  # year at its first read and the last 30 days after, which also fills in
  # days npm counted late; and npm's own count over the last seven days it
  # counted (GithubRepo#npm_week_downloads), the figure its card shows.
  class ReadService < ApplicationService
    FIRST_DAYS = 365
    LATER_DAYS = 30

    attr_accessor :repo

    validates :repo, presence: true
    validate :has_a_package, if: :repo

    private

    def execute
      yesterday = Date.current - 1
      days = NpmDownloadsGateway.daily(repo.npm_package, from: yesterday - (span - 1), to: yesterday)
      week = NpmDownloadsGateway.last_week(repo.npm_package)
      transaction do
        NpmDownloadDay.upsert_all(days.map { |day| day.merge(github_repo_id: repo.id) }, unique_by: %i[github_repo_id day]) if days.any?
        repo.update!(npm_week_downloads: week)
      end
    end

    def span
      repo.npm_download_days.exists? ? LATER_DAYS : FIRST_DAYS
    end

    def has_a_package
      errors.add(:base, "#{repo.name} has no npm package.") if repo.npm_package.blank?
    end
  end
end
