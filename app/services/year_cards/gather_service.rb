module YearCards
  # What a builder's year card draws: their calendar year as their stage
  # counts it (Progress::TallyService over the year, with only the commits
  # visitors see), the hour of each of those commits in their zone, the name
  # the year earns (Persona) and their avatar. A year with no name has no
  # card.
  class GatherService < ApplicationService
    FIRST_YEAR = 2008

    # year: the calendar year, up to the one running in the builder's zone.
    attr_accessor :user, :year
    # facts: a Year. persona: a Persona. avatar: image bytes, or nil.
    # shipped: what the year shipped that the stage lists
    # (Progress::TallyService::Item), oldest first.
    attr_reader :facts, :persona, :avatar, :shipped

    validates :user, presence: true

    # A mark of everything a year's pictures read, which changes with any of
    # it: the builder's settings (zone, branch commits, avatar), their entries
    # (a new, changed or deleted one) and their projects. It keys the drawn
    # pictures (OgImagesController#year), so the dark and the light one come
    # from the same work, and a change draws both again.
    def self.stamp(user)
      parts = [ user.updated_at, user.entries.maximum(:updated_at), user.entries.count, user.github_repos.maximum(:updated_at) ]
      Digest::SHA256.hexdigest(parts.map { |part| part.respond_to?(:iso8601) ? part.iso8601(6) : part.to_s }.join("|")).first(12)
    end
    validates :year, numericality: { only_integer: true, greater_than_or_equal_to: FIRST_YEAR }
    validate :year_begun, if: -> { user && year.is_a?(Integer) }

    # The stage's chart of the year, commits alone, as a visitor sees it with
    # the year's days picked: in December, the 12-month view itself
    # (Progress::Window). A ProgressChart::Compare, or nil. Read only to draw
    # the card, so a check that a year has one reads no chart.
    def chart
      return @chart if defined?(@chart)

      service = Progress::ChartService.new(user: user, range: "#{Date.new(year, 1, 1)}..#{Date.new(year, 12, 31)}", show: %w[commits])
      @chart = (service.chart if service.call)
    end

    private

    def execute
      tally = Progress::TallyService.new(user: user, range: "year", offset: year - today.year, shown_only: true, ranked: true)
      tally.call
      return unless absorb_errors(tally)

      @facts = facts_of(tally)
      @shipped = tally.items.select(&:shipped?)
      @persona = Persona.of(facts)
      return errors.add(:year, "has nothing to name") unless persona

      avatar = ShareCards::AvatarService.new(user: user)
      avatar.call
      @avatar = avatar.avatar
    end

    def year_begun
      errors.add(:year, "has not begun") if year > today.year
    end

    def today
      @today ||= Time.current.in_time_zone(user.zone).to_date
    end

    def facts_of(tally)
      span = tally.period.first..tally.period.last_day
      Year.new(year: year, days: days_in(tally, span), hours: hours_in(span), active_days: tally.totals.active_days,
               launches: tally.totals.shipped, posts: tally.totals.published, shares: shares_of(tally))
    end

    # The commits of each day, every project's and those with none.
    def days_in(tally, span)
      tally.commit_days.each_with_object(Hash.new(0)) do |((date, _repo), count), days|
        days[date] += count if span.cover?(date)
      end
    end

    # {hour => commits} in the builder's zone, in one grouped query over the
    # commits the tally counts.
    def hours_in(span)
      zone = user.zone
      local = "((entries.occurred_at AT TIME ZONE 'UTC') AT TIME ZONE #{ActiveRecord::Base.connection.quote(zone.tzinfo.identifier)})"
      user.entries.counted_on_page.commits.without_hidden_commits
          .where(occurred_at: span.first.in_time_zone(zone)...(span.last + 1).in_time_zone(zone))
          .group(Arel.sql("EXTRACT(HOUR FROM #{local})::int")).count
    end

    def shares_of(tally)
      tally.totals.counts.filter_map do |repo, commits|
        project = repo && commits.positive? && tally.projects.find(repo)
        Year::Share.new(name: project.name, rank: project.rank, commits: commits) if project
      end.sort_by { |share| [ -share.commits, share.name ] }
    end
  end
end
