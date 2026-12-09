module YearCards
  # The name a year earns. The names, their lines and their order come from
  # the week cards' personas (WeekCards::PersonaService, removed 2026-10-23),
  # read over a calendar year; the first rule that holds names the year:
  #   1. a month or more of days in a row: The Marathoner;
  #   2. eight quiet weeks or more, then real work: The Comeback Kid;
  #   3. four launches or more: The Serial Shipper;
  #   4. posts, and too few commits to read their hours: The Storyteller;
  #   5. by commit hours: The Nighthawk, The Night Owl, The Early Bird,
  #      The Daylighter, else The Double Shift.
  # Left out: The Record Breaker (Openstage holds a year of history at most,
  # so no best year to beat), The Headliner and The Launcher (a week's shape),
  # and The Stargazer: a year with no name gets no card.
  class Persona
    STREAK = 30
    QUIET = 8 * 7
    # Commits after the quiet stretch, and in the year for an hours persona:
    # fewer read as noise.
    ENOUGH = 20
    LAUNCHES = 4
    POSTS = 4
    # Windows on a 24-hour clock, from inclusive to exclusive; one may run
    # past midnight. The share of the year's commits each needs.
    HOURS = [
      [ "The Nighthawk", "Most of your building happens after 10 PM", 22, 4, 0.5, "after 10 PM" ],
      [ "The Night Owl", "Most of your building happens after dark", 19, 4, 0.5, "between 7 PM and 4 AM" ],
      [ "The Early Bird", "A good share of your building lands before 9 AM", 4, 9, 0.3, "between 4 AM and 9 AM" ],
      [ "The Daylighter", "Most of your building happens in the working day", 9, 18, 0.6, "between 9 AM and 6 PM" ]
    ].freeze

    # fact: the figure the evidence already states (:streak, :launches,
    # :posts or :commits), which the card does not print twice; nil for none.
    attr_reader :title, :tagline, :evidence, :fact

    # The year's name, or nil for a year too thin to name.
    def self.of(year)
      Rules.new(year).persona
    end

    def initialize(title:, tagline:, evidence:, fact: nil)
      @title = title
      @tagline = tagline
      @evidence = evidence
      @fact = fact
    end

    class Rules
      def initialize(year)
        @year = year
      end

      def persona
        marathon || comeback || serial || storyteller || hours
      end

      private

      attr_reader :year

      def marathon
        run = year.streak
        return unless run && run.days >= STREAK

        named("The Marathoner", "You built every day for a month or more", "#{run.days} days in a row, #{span(run)}", :streak)
      end

      def comeback
        quiet = year.quiet
        return unless quiet && quiet.days >= QUIET && quiet.after >= ENOUGH

        named("The Comeback Kid", "Back to building after a quiet stretch",
              "Nothing for #{quiet.days / 7} weeks, then #{plural(quiet.after, 'commit')}")
      end

      def serial
        return if year.launches < LAUNCHES

        named("The Serial Shipper", "You shipped again and again", "Shipped #{year.launches} times in #{year.year}", :launches)
      end

      def storyteller
        return unless year.commits < ENOUGH && year.posts >= POSTS

        named("The Storyteller", "You wrote about the work", "#{plural(year.posts, 'post')} in #{year.year}", :posts)
      end

      def hours
        commits = year.commits
        return if commits < ENOUGH

        HOURS.each do |title, tagline, from, to, share, words|
          count = in_window(from, to)
          return named(title, tagline, "#{count.to_fs(:delimited)} of #{plural(commits, 'commit')} #{words}", :commits) if count >= share * commits
        end
        named("The Double Shift", "You build by day and again after dark",
              "#{plural(in_window(9, 19), 'commit')} by day, #{in_window(19, 4).to_fs(:delimited)} after 7 PM")
      end

      def named(title, tagline, evidence, fact = nil)
        Persona.new(title: title, tagline: tagline, evidence: evidence, fact: fact)
      end

      def in_window(from, to)
        year.hours.sum { |hour, count| (from < to ? hour >= from && hour < to : hour >= from || hour < to) ? count : 0 }
      end

      # "March 3 to April 13".
      def span(run)
        "#{run.first.strftime('%B %-d')} to #{run.last.strftime('%B %-d')}"
      end

      def plural(count, word)
        "#{count.to_fs(:delimited)} #{count == 1 ? word : word.pluralize}"
      end
    end
  end
end
