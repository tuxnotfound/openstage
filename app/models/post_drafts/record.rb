module PostDrafts
  # What the model reads about the features a builder picked on one project,
  # the user turn of the call: the text record() builds in the drafted-posts
  # test (control-tower/scripts/draft-test.py), from what Openstage stores,
  # with each feature's commits under its name. Each commit is its title and,
  # once read, its line counts and the words it added where people see them
  # (SeenWords); never its message's body, its files or the rest of its
  # patch. Times are in the builder's zone. On Draft again, the drafts already
  # written for the same features end it, so the next takes another angle.
  class Record
    LANGUAGES = 5

    attr_reader :period_start, :period_end

    # features: each picked feature's name and its commits.
    # drafts: the texts already written for them, oldest first.
    def initialize(user, repo, features, drafts: [], now: Time.current)
      @user = user
      @repo = repo
      @features = features.map { |name, commits| [ name, commits.sort_by { |commit| [ commit.occurred_at, commit.id ] } ] }
                          .sort_by { |_name, commits| [ commits.first.occurred_at, commits.first.id ] }
      @drafts = drafts
      @period_start = commits.map(&:landed_at).min || now
      @period_end = now
    end

    def text
      [ *head, *feature_lines, *languages_lines, *drafts_lines ].join("\n") + "\n"
    end

    def commits
      @commits ||= @features.flat_map(&:last)
    end

    def commits_count
      commits.size
    end

    private

    def head
      [ "Project: #{@repo.name}", ("About: #{@repo.project_description}" if @repo.project_description.present?),
        "Started: #{started.strftime('%-d %b %Y')}. The period ends on its day #{(last_day - started).to_i + 1}. #{public_commits} public commits.",
        "Period: #{span}" ].compact
    end

    # Numbered on from one feature to the next.
    def feature_lines
      number = 0
      @features.each_with_index.flat_map do |(name, commits), index|
        [ "", "#{feature_label(index)}: #{name}. Its commits, oldest first:",
          *commits.flat_map { |commit| [ "#{number += 1}. #{local(commit.occurred_at).strftime('%a %-d %b, %H:%M')}. #{commit.title}#{counts(commit)}", *seen(commit) ] } ]
      end
    end

    def feature_label(index)
      @features.one? ? "Feature" : "Feature #{index + 1} of #{@features.size}"
    end

    def counts(commit)
      return "" unless commit.stats_fetched_at

      " (+#{commit.additions.to_i} -#{commit.deletions.to_i} lines, #{commit.files_changed.to_i} file#{'s' unless commit.files_changed == 1})"
    end

    def seen(commit)
      words = commit.seen_words.to_a
      words.any? ? [ "   Words people see: #{words.map { |text| "\"#{text}\"" }.join('; ')}" ] : []
    end

    def languages_lines
      lines = commits.each_with_object(Hash.new(0)) { |commit, sum| commit.languages.to_h.each { |name, count| sum[name] += count.to_i } }
      return [] if lines.empty?

      top = lines.each_with_index.sort_by { |(_name, count), index| [ -count, index ] }.first(LANGUAGES).map { |(name, _count), _index| name }
      [ "", "Languages, most lines first: #{top.join(', ')}" ]
    end

    def drafts_lines
      return [] if @drafts.empty?

      [ "", "The builder asked for another draft. The drafts already written for these features:", *@drafts.flat_map { |draft| [ "---", draft ] }, "---" ]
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
