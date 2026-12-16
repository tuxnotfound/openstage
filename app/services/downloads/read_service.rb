module Downloads
  # Reads a project's npm downloads: each day's into NpmDownloadDay, every
  # day since its package's first at its first read, so they add up to its
  # downloads all time (Projects::Figures), and the last 30 days after, which
  # also fills in days npm counted late; and npm's own count over the last
  # seven days it counted (GithubRepo#npm_week_downloads), the figure its card
  # shows.
  class ReadService < ApplicationService
    LATER_DAYS = 30
    # npm answers at most 18 months a read, and counts no day before its
    # first.
    SPAN_DAYS = 540
    NPM_FIRST_DAY = Date.new(2015, 1, 10)

    attr_accessor :repo

    validates :repo, presence: true
    validate :has_a_package, if: :repo

    private

    def execute
      yesterday = Date.current - 1
      days = repo.npm_download_days.exists? ? later_days(yesterday) : every_day(yesterday)
      week = NpmDownloadsGateway.last_week(repo.npm_package)
      transaction do
        NpmDownloadDay.upsert_all(days.map { |day| day.merge(github_repo_id: repo.id) }, unique_by: %i[github_repo_id day]) if days.any?
        repo.update!(npm_week_downloads: week)
      end
    end

    def later_days(yesterday)
      NpmDownloadsGateway.daily(repo.npm_package, from: yesterday - (LATER_DAYS - 1), to: yesterday)
    end

    # Read back a span at a time until one with no download, as npm writes
    # the days before a package; those days are not kept.
    def every_day(yesterday)
      spans = []
      to = yesterday
      while to >= NPM_FIRST_DAY
        from = [ to - (SPAN_DAYS - 1), NPM_FIRST_DAY ].max
        spans.unshift(NpmDownloadsGateway.daily(repo.npm_package, from: from, to: to))
        break if spans.first.sum { |day| day[:downloads] }.zero?

        to = from - 1
      end
      spans.flatten.drop_while { |day| day[:downloads].zero? }
    end

    def has_a_package
      errors.add(:base, "#{repo.name} has no npm package.") if repo.npm_package.blank?
    end
  end
end
