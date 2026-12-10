module Progress
  # The numbers the pages count, in the order every page lists them: where
  # each one happens (its group), whether it counts over a window (a flow,
  # like commits) or stands at a point in time (a level, like MRR), whether
  # it is money, and whether a chart draws it or only shows it beside
  # another number in its tooltip. A project's builder picks which of its
  # numbers its visitors see (GithubRepo#hidden_numbers); Openstage's own
  # numbers are analytics' alone, and no project picks them. Stars and pull
  # requests join as rows here.
  class Numbers
    # one: its name inside a sentence for one of it ("site visit");
    # pickable: a project's builder shows it or hides it; beside: for a
    # number that draws no line of its own, the key of the number with lines
    # whose tooltip shows it, and without which no row shows it (shown): site
    # visitors and visitors, whose lines would only retrace those of site
    # visits and views, sit beside them. nil for every number with lines.
    # bars: a chart draws it as bars, each project's part stacked on the
    # others', as the landing's sample draws commits; every other number it
    # draws in lines. short: its name where a phone has no room for its
    # label, as on a builder's page's pills; its label unless given.
    Number = Data.define(:key, :label, :one, :group, :level, :money, :pickable, :beside, :bars, :short) do
      def initialize(beside: nil, bars: false, short: nil, **fields)
        super(beside: beside, bars: bars, short: short || fields[:label], **fields)
      end

      def level?
        level
      end

      def money?
        money
      end

      def bars?
        bars
      end

      # Whether a window drawn by day draws each point as its 7-day average
      # (Window#average?): a flow drawn in lines. A level stands where it
      # stood, and a bar counts its own day.
      def averaged?
        !level? && !bars?
      end

      # Whether a chart draws it in lines of its own, so a toggle offers it.
      def drawable?
        beside.nil?
      end

      # Its name inside a sentence: "site visits", but "MRR".
      def word
        label.match?(/\A[A-Z]{2,}\z/) ? label : label.downcase
      end

      # Its name after an amount as the pages write it: "1 site visit", "3 site visits".
      def word_after(amount)
        amount == "1" ? one : word
      end
    end

    ALL = [
      Number.new(key: "commits", label: "Commits", one: "commit", group: "On GitHub", level: false, money: false, pickable: true, bars: true),
      Number.new(key: "mrr", label: "MRR", one: "MRR", group: "On Stripe", level: true, money: true, pickable: true),
      Number.new(key: "customers", label: "Paying customers", short: "Customers", one: "paying customer", group: "On Stripe", level: true, money: false, pickable: true),
      Number.new(key: "visits", label: "Site visits", short: "Visits", one: "site visit", group: "On your websites", level: false, money: false, pickable: true),
      Number.new(key: "site_visitors", label: "Site visitors", one: "site visitor", group: "On your websites", level: false, money: false, pickable: true, beside: "visits"),
      Number.new(key: "visitors", label: "Visitors", one: "visitor", group: "On Openstage", level: false, money: false, pickable: false, beside: "views"),
      Number.new(key: "views", label: "Views", one: "view", group: "On Openstage", level: false, money: false, pickable: false),
      Number.new(key: "follows", label: "New followers", one: "new follower", group: "On Openstage", level: false, money: false, pickable: false),
      Number.new(key: "clicks", label: "Clicks out", one: "click out", group: "On Openstage", level: false, money: false, pickable: false)
    ].freeze

    # The numbers a project's builder shows its visitors or hides from them.
    PICKABLE = ALL.select(&:pickable).map(&:key).freeze
    # The numbers a chart draws as bars (Number#bars?), as the chart's script
    # knows them (BAR_NUMBERS in charts/filter/lines.ts).
    BARS = ALL.select(&:bars?).map(&:key).freeze
    # The numbers Openstage's script counts on a project's website: visitors
    # see them only while it counts there (GithubRepo#public_number?).
    SITE = %w[visits site_visitors].freeze
    # The numbers read from a builder's payment provider, which a project
    # counts on Pro alone (Progress::ChartService).
    REVENUE = %w[mrr customers].freeze

    def self.find(key)
      ALL.find { |number| number.key == key.to_s }
    end

    # The numbers some keys name, once each, in the pages' order.
    def self.in_order(keys)
      wanted = Array(keys).map(&:to_s)
      ALL.select { |number| wanted.include?(number.key) }
    end

    # The numbers a tooltip shows beside a number's own value, in the pages'
    # order (Number#beside).
    def self.beside(number)
      ALL.select { |other| other.beside == number.key }
    end

    # Of the numbers a row would show on their own, by key, the ones it
    # shows: one that sits beside another only while it shows that one too,
    # as a chart shows it only in that one's tooltip.
    def self.shown(keys)
      keys = Array(keys)
      keys.select { |key| (other = find(key)&.beside).nil? || keys.include?(other) }
    end
  end
end
