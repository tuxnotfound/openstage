module PostDrafts
  # The projects a builder can ask a draft for now: each project on their
  # stage with three or more commits a stranger sees that reached its page
  # since the later of seven days ago and the builder's last entry logged by
  # hand on it, busiest first,
  # then by name. And how many of the day's drafts are left, three on Free
  # and ten on Pro.
  #
  # The dashboard reads it on every visit, so it costs the same few queries
  # for 394 repos or a bot's 700 commits a day: a count by project for the
  # seven days, the last hand-logged entry by project, a recount for the
  # projects that have one in the window, and the projects themselves.
  class Offer
    WINDOW = 7.days
    LEAST = 3

    Row = Data.define(:repo, :commits, :since)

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

    # The day is the builder's own; a draft that did not arrive is not counted.
    def drafts_left
      @drafts_left ||= [ PostDraft.daily_for(@user) - @user.post_drafts.answered.where(created_at: @now.in_time_zone(@user.zone).beginning_of_day..).count, 0 ].max
    end

    private

    def offered_rows
      counts = counts_since_start.select { |_name, commits| commits >= LEAST }
      return [] if counts.empty?

      @user.github_repos.included_repos.where(full_name: counts.keys).map { |repo| Row.new(repo: repo, commits: counts[repo.full_name], since: start_of(repo.full_name)) }
           .sort_by { |row| [ -row.commits, row.repo.name ] }
    end

    # Each project's commits in the window, recounted from its last hand-logged
    # entry where it has one there.
    def counts_since_start
      counts = window.group(:repo_name).count
      return counts if counts.empty?

      @logged = last_logged(counts.keys)
      recounted = @logged.any? ? recount : {}
      counts.to_h { |name, commits| [ name, @logged.key?(name) ? recounted.fetch(name, 0) : commits ] }
    end

    def window
      self.class.commits(@user).where(landed_at: (@now - WINDOW)..@now)
    end

    def last_logged(names)
      @user.entries.manual.where(repo_name: names, occurred_at: (@now - WINDOW)..@now).group(:repo_name).maximum(:occurred_at)
    end

    def recount
      since_logged = @logged.map { |name, at| Entry.where(repo_name: name).where("entries.landed_at > ?", at) }.reduce(:or)
      window.merge(since_logged).group(:repo_name).count
    end

    def start_of(name)
      [ @now - WINDOW, @logged&.dig(name) ].compact.max
    end
  end
end
