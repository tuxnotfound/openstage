module PostDrafts
  # What the model reads about one project's period, the user turn of the
  # call: the text record() builds in the drafted-posts test
  # (control-tower/scripts/draft-test.py), from what Openstage stores. Each
  # commit is its title and, once read, its line counts; never its message's
  # body, its files or its patch. Times are in the builder's zone.
  class Record
    # A bot's day can hold hundreds; the newest are read.
    MOST = 60
    LANGUAGES = 5

    attr_reader :period_start, :period_end

    def initialize(user, row, now: Time.current)
      @user = user
      @repo = row.repo
      @period_start = row.since
      @period_end = now
    end

    def text
      [ *head, "", commits_head, *commit_lines, *languages_lines ].join("\n") + "\n"
    end

    # Every commit in the period, the ones past the newest 60 included.
    def commits_count
      @commits_count ||= listed.size < MOST ? listed.size : period_commits.count
    end

    private

    def head
      [ "Project: #{@repo.name}", ("About: #{@repo.project_description}" if @repo.project_description.present?),
        "Started: #{started.strftime('%-d %b %Y')}. The period ends on its day #{(last_day - started).to_i + 1}. #{public_commits} public commits.",
        "Period: #{span}" ].compact
    end

    def commits_head
      return "Commits that reached the default branch in the period, oldest first:" if commits_count <= MOST

      "The last #{MOST} of the #{commits_count} commits that reached the default branch in the period, oldest first:"
    end

    def commit_lines
      listed.each_with_index.map do |commit, index|
        "#{index + 1}. #{local(commit.occurred_at).strftime('%a %-d %b, %H:%M')}. #{commit.title}#{counts(commit)}"
      end
    end

    def counts(commit)
      return "" unless commit.stats_fetched_at

      " (+#{commit.additions.to_i} -#{commit.deletions.to_i} lines, #{commit.files_changed.to_i} file#{'s' unless commit.files_changed == 1})"
    end

    def languages_lines
      lines = listed.each_with_object(Hash.new(0)) { |commit, sum| commit.languages.to_h.each { |name, count| sum[name] += count.to_i } }
      return [] if lines.empty?

      top = lines.each_with_index.sort_by { |(_name, count), index| [ -count, index ] }.first(LANGUAGES).map { |(name, _count), _index| name }
      [ "", "Languages, most lines first: #{top.join(', ')}" ]
    end

    # The 60 that reached the branch last, oldest written first.
    def listed
      @listed ||= period_commits.order(landed_at: :desc, occurred_at: :desc, id: :desc).limit(MOST).sort_by { |commit| [ commit.occurred_at, commit.id ] }
    end

    def period_commits
      Offer.commits(@user).where(repo_name: @repo.full_name).where("entries.landed_at > ?", @period_start).where(landed_at: ..@period_end)
    end

    # The day of the builder's first entry a stranger sees on the project.
    def started
      @started ||= local(project_entries.minimum(:occurred_at) || @period_start).to_date
    end

    def project_entries
      @user.entries.publicly_listed.without_tooling_noise.without_hidden_commits.where(repo_name: @repo.full_name)
    end

    def public_commits
      Offer.commits(@user).where(repo_name: @repo.full_name).count
    end

    def span
      first = local(@period_start).to_date
      return last_day.strftime("%a %-d %b %Y") if first == last_day

      "#{first.strftime('%a %-d %b')} to #{last_day.strftime('%a %-d %b %Y')}"
    end

    def last_day
      local(@period_end).to_date
    end

    def local(time)
      time.in_time_zone(@user.zone)
    end
  end
end
