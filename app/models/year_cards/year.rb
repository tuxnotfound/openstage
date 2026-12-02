module YearCards
  # A builder's calendar year as their year card tells it, counted as their
  # stage counts it (YearCards::GatherService): only what visitors see, each
  # day and hour in the builder's zone.
  #
  # days: {Date => commits} for each day with commits. hours: {hour => commits},
  # 0 to 23. active_days: days with a commit or a shipped or published entry,
  # as the stage counts them. launches and posts: the shipped and published
  # entries the stage counts. shares: a Share per project with commits in
  # the year, busiest first.
  class Year
    # A run of days: the longest streak, or the longest quiet stretch.
    # after: the commits from the day the quiet stretch ended.
    Run = Data.define(:days, :first, :last, :after)
    # rank: the project's colour (ProgressChart::Palette); nil past it.
    Share = Data.define(:name, :rank, :commits)

    attr_reader :year, :days, :hours, :active_days, :launches, :posts, :shares

    def initialize(year:, days:, hours:, active_days:, launches:, posts:, shares:)
      @year = year
      @days = days
      @hours = hours
      @active_days = active_days
      @launches = launches
      @posts = posts
      @shares = shares
    end

    # The year a card shows on `today`: the one running, or in January the one
    # that just ended, as year-in-review cards go.
    def self.shown_on(today)
      today.month == 1 ? today.year - 1 : today.year
    end

    # Whether the recap is offered on `today`, December 1 to January 31: the
    # header's link, the landing's slide and /recap.
    def self.season?(today)
      today.month.in?([ 12, 1 ])
    end

    def commits
      days.values.sum
    end

    def projects
      shares.size
    end

    # The most days in a row with commits; nil without any.
    def streak
      runs.max_by { |run| [ run.size, run.first.jd ] }&.then { |run| Run.new(days: run.size, first: run.first, last: run.last, after: nil) }
    end

    # The longest stretch with no commits between two days with them; nil
    # with fewer than two such days. Before the first commit of the year
    # there may be no work at all, so it never counts.
    def quiet
      dates = days.keys.sort
      gap = dates.each_cons(2).max_by { |a, b| [ b - a, a.jd ] }
      return unless gap

      before, back = gap
      Run.new(days: (back - before - 1).to_i, first: before + 1, last: back - 1, after: days.sum { |date, n| date >= back ? n : 0 })
    end

    private

    def runs
      days.keys.sort.slice_when { |a, b| b != a + 1 }.to_a
    end
  end
end
