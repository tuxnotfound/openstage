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
    attr_reader :facts, :persona, :avatar

    validates :user, presence: true
    validates :year, numericality: { only_integer: true, greater_than_or_equal_to: FIRST_YEAR }
    validate :year_begun, if: -> { user && year.is_a?(Integer) }

    private

    def execute
      tally = Progress::TallyService.new(user: user, range: "year", offset: year - today.year, shown_only: true, ranked: true)
      tally.call
      return unless absorb_errors(tally)

      @facts = facts_of(tally)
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
      weeks = whole_weeks(tally.buckets)
      tally.totals.counts.filter_map do |repo, commits|
        project = repo && commits.positive? && tally.projects.find(repo)
        next unless project

        Year::Share.new(name: project.name, rank: project.rank, commits: commits,
                        weeks: weeks.map { |bucket| bucket.counts.fetch(repo, 0) })
      end.sort_by { |share| [ -share.commits, share.name ] }
    end

    # The weeks the card draws: all but the one running, unless it is the
    # only one, since a few days of it would end the line in a fall. Its
    # commits still count in the year's figures.
    def whole_weeks(buckets)
      running = buckets.last&.span
      return buckets unless buckets.size > 1 && running.current && running.last < running.monday + 6

      buckets[0...-1]
    end
  end
end
