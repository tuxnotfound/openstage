module Progress
  # A builder's projects in order of all-time public commits, the ones they
  # pinned (GithubRepo#pinned) first, in the order they set
  # (GithubRepo#pin_position). The order fixes each project's color,
  # so a project keeps it on every tab and card; once the builder pins any,
  # the rest rank past the palette, so only pinned projects wear one.
  # Projects with tagged entries and no commits come last. The reads that rank
  # them also say when each project's commits and entries began, so a page
  # that needs those too, for where its chart starts (TallyService,
  # CountService), does not read the builder's history again.
  class Projects
    # Below this many public commits a project's page stays out of search:
    # the sitemap leaves it out and the page says noindex. A page with a
    # commit or two reads as thin, and Google holds thin pages against the
    # rest of the site. It goes in once the project fills.
    INDEXED_COMMITS = 10

    # rank: 0 for the project with the most commits, or the first pinned one;
    # past ProgressChart::Palette::SIZE for one that wears no colour.
    Project = Data.define(:repo, :name, :commits, :rank) do
      def indexed?
        commits >= INDEXED_COMMITS
      end
    end

    # entries: the builder's public entries, tooling noise left out; pinned:
    # the full names of the repos they pinned, in the order they set
    # (GithubRepo.pinned_names).
    def initialize(entries, pinned:)
      @entries = entries
      @pinned = pinned.each_with_index.to_h
    end

    def all
      @all ||= begin
        counts = commits.filter_map { |repo, count| [ repo, count ] if repo }.to_h
        repos = counts.sort_by { |repo, n| [ -n, repo ] }.map(&:first)
        repos += (first_highlights.keys.compact - repos).sort
        ranked(repos).map { |repo, rank| Project.new(repo: repo, name: name_of(repo, repos), commits: counts.fetch(repo, 0), rank: rank) }
      end
    end

    def find(repo)
      all.find { |project| project.repo == repo }
    end

    # The time of each project's first commit, ever, by repo, the commits
    # with no project under nil. shown: only the projects that show their
    # commits to visitors (GithubRepo#hidden_numbers).
    def first_commits(shown: false)
      commits.to_h { |repo, _count, first, first_shown| [ repo, shown ? first_shown : first ] }.compact
    end

    # The time of each project's last commit, ever, by repo.
    def last_commits
      commits.to_h { |repo, _count, _first, _first_shown, last| [ repo, last ] }.compact
    end

    # The time of each project's first shipped or published entry, ever, the
    # entries with no project under nil.
    def first_highlights
      @first_highlights ||= @entries.highlights.group(:repo_name).minimum(:occurred_at)
    end

    private

    # [repo, commits, first commit, first commit visitors see, last commit]
    # per repo.
    def commits
      @commits ||= @entries.commits.group(:repo_name).pluck(:repo_name, Arel.sql("COUNT(*)"), Arel.sql("MIN(entries.occurred_at)"),
                                                            Arel.sql("MIN(entries.occurred_at) FILTER (WHERE #{Entry::HIDDEN_COMMITS_SQL})"),
                                                            Arel.sql("MAX(entries.occurred_at)"))
    end

    # [repo, rank] in rank order: the pinned ones first, in their builder's
    # order, then the rest from past the palette. With none pinned among
    # them, each in its place.
    def ranked(repos)
      first, rest = repos.partition { |repo| @pinned.key?(repo) }
      return repos.each_with_index.to_a if first.empty?

      first = first.sort_by { |repo| @pinned.fetch(repo) }
      start = [ first.size, ProgressChart::Palette::SIZE ].max
      first.each_with_index.to_a + rest.each_with_index.map { |repo, i| [ repo, start + i ] }
    end

    # The short name, unless two repos share it.
    def name_of(repo, repos)
      short = repo.split("/").last
      repos.count { |other| other.split("/").last == short } > 1 ? repo : short
    end
  end
end
