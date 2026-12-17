# A GitHub user's stage as a visitor sees it before signing in
# (Previews::BuildService): who they are, their projects ranked by what
# they work on now, the chart of those months (Preview::Section), a
# card per project with a colour, its stars while it has any, and their
# latest commits. Built from
# GitHub's public data (GithubProfileGateway::Profile), stored nowhere.
class Preview
  RANGE = "12m".freeze
  WEEKS = Progress::SummarizeService::WEEKS
  RECENT_GROUPS = Progress::GatherService::RECENT_GROUPS
  # Projects past the cards listed by name; GitHub lists the rest.
  LISTED = 20
  # The days that say what a builder works on now, as on the stage.
  RECENT_DAYS = Progress::Projects::RECENT_DAYS

  # A project's card, as the stage draws one from GitHub alone. weeks: its
  # commits per ISO week, oldest first, this week last, for its line. Its
  # count is the 12 months' the headline sums, whose first day comes up to
  # two weeks after the first of the 52 weeks: torvalds' cards summed 75
  # commits more than his headline when they counted the weeks.
  Card = Data.define(:project, :repo, :weeks, :last_commit) do
    delegate :name, :rank, :commits, to: :project
    delegate :description, :url, :homepage, to: :repo

    def archived?
      repo.archived
    end

    # As a stage card's (Projects::Facts): its stars while above zero. Its
    # downloads wait for its builder to sign up, as finding a package costs
    # a read of each repo.
    def facts
      repo.stars.positive? ? { "stars" => repo.stars } : {}
    end
  end

  # A row of Recent commits: one project's commits on one day, newest first.
  Group = Data.define(:project, :date, :commits)

  # quiet_repos: with no commits in the 12 months, public repos the stage
  # would show once they get one (GithubProfileGateway::RecentRepo).
  attr_reader :profile, :latest, :today, :quiet_repos

  delegate :login, :avatar_url, :bio, :website, :private_contributions, to: :profile

  # The first day a preview reads: the 12-month chart's first or the cards'
  # first week, whichever is earlier.
  def self.first_day(today)
    [ Progress::Window.new(range: RANGE, today: today, first_activity: nil).first, first_week(today) ].min
  end

  # The Monday that starts the cards' 52 weeks.
  def self.first_week(today)
    today - (today.cwday - 1) - ((WEEKS - 1) * 7)
  end

  # latest: GithubProfileGateway::Commit, newest first.
  def initialize(profile:, latest:, today:, quiet_repos: [])
    @profile = profile
    @latest = latest
    @today = today
    @quiet_repos = quiet_repos
  end

  def display_name
    profile.name || login
  end

  # The repos with commits in the window: the busiest over the last
  # RECENT_DAYS first, then the busiest over the window: what a builder
  # works on now leads, the most worked on first, rather than a project
  # they left months ago. The rank gives a project its colour, as on the
  # stage.
  def projects
    @projects ||= begin
      recent = (today - (RECENT_DAYS - 1))..today
      counted = profile.repos.filter_map { |repo| [ repo, commits_in(repo, window.span) ] if commits_in(repo, window.span).positive? }
      counted.sort_by { |repo, count| [ -commits_in(repo, recent), -count, repo.full_name ] }.each_with_index.map do |(repo, count), rank|
        Progress::Projects::Project.new(repo: repo.full_name, name: repo.name, commits: count, rank: rank)
      end
    end
  end

  def commits
    projects.sum(&:commits)
  end

  def empty?
    projects.empty?
  end

  # A card per project with a colour; the rest are listed after them.
  def cards
    projects.select { |project| ProgressChart::Palette.colored?(project.rank) }.map { |project| card(project) }
  end

  def rest
    projects.reject { |project| ProgressChart::Palette.colored?(project.rank) }
  end

  def window
    @window ||= Progress::Window.new(range: RANGE, today: today, first_activity: first_activity)
  end

  def section
    @section ||= Section.new(self)
  end

  # Commits per project in each of the window's points, and over its span.
  def counts(days)
    projects.to_h { |project| [ project.repo, commits_in(repo(project.repo), days) ] }
  end

  # The latest commits by project and day, as many rows as the stage shows.
  def recent
    groups = latest.group_by { |commit| [ commit.repo, commit.authored_at.utc.to_date ] }
    groups.filter_map do |(full_name, date), commits|
      project = projects.find { |own| own.repo == full_name }
      Group.new(project: project, date: date, commits: commits) if project
    end.first(RECENT_GROUPS)
  end

  private

  def repo(full_name)
    profile.repos.find { |repo| repo.full_name == full_name }
  end

  def commits_in(repo, days)
    repo.days.sum { |day, count| days.cover?(day) ? count : 0 }
  end

  def first_activity
    profile.repos.flat_map { |repo| repo.days.keys }.min
  end

  def card(project)
    repo = repo(project.repo)
    first = self.class.first_week(today)
    weeks = Array.new(WEEKS, 0)
    repo.days.each do |day, count|
      week = (day - first).to_i / 7
      weeks[week] += count if day >= first && week < WEEKS
    end
    Card.new(project: project, repo: repo, weeks: weeks, last_commit: repo.days.keys.max)
  end
end
