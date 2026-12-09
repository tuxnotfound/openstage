module PostDrafts
  # The projects a builder can ask a draft for now: each project on their
  # stage with three or more commits a stranger sees that reached its page in
  # the last seven days, busiest first, then by name. And how many of the
  # day's drafts are left, three on Free and ten on Pro.
  #
  # The dashboard reads it on every visit, so it costs the same two queries
  # for 394 repos or a bot's 700 commits a day: a count by project for the
  # seven days, and the projects themselves.
  class Offer
    WINDOW = 7.days
    LEAST = 3
    # A bot's week can hold hundreds; the newest are grouped into features.
    MOST = 60

    Row = Data.define(:repo, :commits)

    # Merges carry no work of their own (git's own titles are tooling noise
    # already); a draft reads past them, and the page keeps them.
    MERGE_SQL = '^merge \\S+ into \\S+'.freeze

    # The commits a stranger sees on the builder's pages, less merges.
    def self.commits(user)
      user.entries.publicly_listed.without_tooling_noise.without_hidden_commits.commits.where.not("entries.title ~* ?", MERGE_SQL)
    end

    def initialize(user, now: Time.current)
      @user = user
      @now = now
    end

    def rows
      @rows ||= offered_rows
    end

    def any?
      rows.any?
    end

    def row_for(repo)
      rows.find { |row| row.repo.id == repo.id }
    end

    # The newest 60 of a project's commits in the window, the last to reach
    # its page first: what its features are made of.
    def commits_for(repo)
      window.where(repo_name: repo.full_name).order(landed_at: :desc, occurred_at: :desc, id: :desc).limit(MOST)
    end

    # The day is the builder's own; a draft that did not arrive is not counted.
    def drafts_left
      @drafts_left ||= [ PostDraft.daily_for(@user) - @user.post_drafts.answered.where(created_at: @now.in_time_zone(@user.zone).beginning_of_day..).count, 0 ].max
    end

    private

    def offered_rows
      counts = window.group(:repo_name).count.select { |_name, commits| commits >= LEAST }
      return [] if counts.empty?

      @user.github_repos.included_repos.where(full_name: counts.keys).map { |repo| Row.new(repo: repo, commits: counts[repo.full_name]) }
           .sort_by { |row| [ -row.commits, row.repo.name ] }
    end

    def window
      self.class.commits(@user).where(landed_at: (@now - WINDOW)..@now)
    end
  end
end
