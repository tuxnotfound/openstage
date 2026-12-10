module Progress
  # What a chart filter shows from its rows and their counts over a window,
  # on every chart page: each number a row shows, for the table; of those
  # the chart can draw (Numbers::Number#drawable?), each one's total for the
  # rows in view, the window before's and each row's part of it; the numbers
  # drawn (those asked for, else the page's own, else the first); and the
  # one chart of them, from where the numbers drawn start for the rows in
  # view with a colour, else for every row in view, with what its tooltip
  # shows beside them (Numbers.beside). A row past the palette has none: it
  # counts in the totals and draws no line (ProgressChart::Compare#lines).
  # Visitors see a row's number only while it reads above zero over the
  # window (seen?); the builder's own view lists it at zero too.
  class DrawService < ApplicationService
    # The numbers a chart draws at once, each in its own line.
    MAX_DRAWN = 3

    # A number a row shows, with its total for the rows in view over the
    # window (nil when none of them shows it), the window before's (nil with
    # nothing to compare with), and the part of each row in view with any,
    # as [row, count].
    Total = Data.define(:number, :value, :previous, :split)
    # A row's cell under one of the table's numbers: its value over the
    # window where the table lists it (nil otherwise), the window before's
    # where visitors see it, whether they do, and on the builder's own table
    # its switch (pick) or what stands in its place (link, Row#link).
    Cell = Data.define(:number, :value, :previous, :shown, :pick, :link)

    # rows: Progress::Rows, in the page's order; counts: a Progress::Counts;
    # totals_window: the Window the totals cover. show: the numbers asked for, by key
    # in line order; default_show: the page's own. average: each point a
    # 7-day average; lone: one project's page; per: what a row is, "project"
    # or "page". items: the shipped and published entries the page lists,
    # which the chart marks. builder: the builder's own view. numbers: the
    # numbers the page lists, in its order; every one, in the pages' order
    # (Numbers::ALL), for none. single: whether the page opens on one number
    # in lines at most, over its numbers in bars, as a builder's page does.
    attr_accessor :rows, :counts, :totals_window, :show, :default_show, :average, :lone, :per, :items, :builder, :numbers, :single
    # shown: every number a row shows, in the page's order, the table's;
    # totals: a Total of each the chart can draw, the toggles'; window: the
    # chart's points.
    attr_reader :shown, :totals, :drawn, :default_drawn, :window, :chart

    validates :counts, :totals_window, presence: true

    # The first day a row counted a number it shows, or the window's first
    # activity when that came earlier; nil with neither. The calendar offers
    # no day before it, and a number a row hides dates nothing.
    def earliest
      firsts = Numbers::ALL.filter_map { |number| counts.first_day(number.key, Array(rows).select { |row| row.shows?(number.key) }.map(&:key)) }
      [ totals_window.first_activity, *firsts ].compact.min
    end

    # A row's cells under the table's numbers (columns); manage: the
    # builder's own table, where they pick what visitors see; links: Set up
    # and Paused in a switch's place (Row#link), on that table and on
    # analytics.
    def cells(row, columns, manage: false, links: manage)
      columns.map do |number|
        key = number.key
        shown = seen?(row, key)
        link = (row.link(key) if links)
        Cell.new(number: number, value: listed(number, row, shown || (manage && row.counts?(key)), link), previous: (previous(number, [ row ]) if shown),
                 shown: shown, pick: (row.pick(key) if manage), link: link)
      end
    end

    # A number's Total, for the rows in view: a toggle's, and on analytics a
    # figure's too, for a number that draws no line (Numbers::Number#beside).
    def total(number)
      in_view = showing(number)
      split = in_view.map { |row| [ row, value(number, row) ] }
      Total.new(number: number, value: (split.sum(&:last) if in_view.any?), previous: previous(number, in_view), split: split.select { |_, count| count.positive? })
    end

    private

    def execute
      @shown = (numbers || Numbers::ALL).select { |number| Array(rows).any? { |row| seen?(row, number.key) } }
      @totals = shown.select(&:drawable?).map { |number| total(number) }
      @default_drawn = opening(drawable(default_show))
      @drawn = drawable(show).presence || default_drawn.presence || totals.first(1).map(&:number)
      @chart = draw
    end

    # The numbers some keys name that the chart can draw, as the totals have
    # them: a number no row shows, or one that sits beside another, is left
    # out, as if never asked for.
    def drawable(keys)
      numbers = totals.map(&:number)
      Array(keys).filter_map { |key| numbers.find { |number| number.key == key } }.uniq.first(MAX_DRAWN)
    end

    # The numbers a page opens on: on a builder's page (single), those in
    # bars and the first of the rest, as the landing's sample draws them.
    def opening(numbers)
      return numbers unless single

      bars, lines = numbers.partition(&:bars?)
      bars + lines.first(1)
    end

    def draw
      @window = Window.new(range: totals_window.range, today: totals_window.today, first_activity: first_drawn_day)
      lines = drawn.flat_map { |number| showing(number).map { |row| line(number, row) } }
      ProgressChart::Compare.new(window: window, lines: lines, beside: beside_lines, numbers: drawn, items: Array(items),
                                 average: average? && drawn.any?(&:averaged?), lone: lone.present?, per: per || "project", currency: counts.currency,
                                 builder: builder.present?)
    end

    # What the tooltip shows beside each number drawn (Numbers.beside), of
    # the rows that draw its lines and show it too: a project's site
    # visitors beside its site visits, never a project's that hides them.
    def beside_lines
      drawn.flat_map do |number|
        Numbers.beside(number).flat_map { |other| showing(number).select { |row| seen?(row, other.key) }.map { |row| line(other, row) } }
      end
    end

    # Where the numbers drawn start for the rows in view with a colour, which
    # draw the lines; else for every row in view, so a chart whose counts are
    # all past the palette still spans them, and its note says why it draws
    # no line.
    def first_drawn_day
      boxed = drawn.filter_map { |number| counts.first_day(number.key, showing(number).select(&:boxed?).map(&:key)) }.min
      boxed || drawn.filter_map { |number| counts.first_day(number.key, showing(number).map(&:key)) }.min
    end

    def showing(number)
      Array(rows).select { |row| row.on && seen?(row, number.key) }
    end

    # Whether visitors see a row's number: one it shows, while it reads above
    # zero over the window, a level at any point in it. Its builder sees it
    # at zero too.
    def seen?(row, key)
      return row.shows?(key) if builder

      @seen ||= {}
      @seen.fetch([ row, key ]) { @seen[[ row, key ]] = row.shows?(key) && counts.above_zero?(key, row.key, totals_window.span) }
    end

    def average?
      average.present?
    end

    # A level's total is its peak: it draws its line while it stood at anything
    # in the window, even if it ends at nothing.
    def line(number, row)
      values = counts.per_point(number.key, row.key, window.buckets, average: average? && number.averaged?)
      ProgressChart::Compare::Line.new(repo: row.key, name: row.name, rank: row.rank, color_class: row.color_class, number: number, values: values,
                                       total: number.level? ? values.max : counts.sum(number.key, row.key, window.days), start: first_point(number, row))
    end

    # The point holding the row's first counted day of the number; the chart's
    # first with none known.
    def first_point(number, row)
      first = counts.first_day(number.key, [ row.key ])
      (window.buckets.index { |bucket| bucket.last >= first } if first) || 0
    end

    # A row's count of a number over the window.
    def value(number, row)
      counts.sum(number.key, row.key, totals_window.span)
    end

    # Its value where the table lists it (listing); beside a link (Paused,
    # Set up), only when the window has any.
    def listed(number, row, listing, link)
      return unless listing

      count = value(number, row)
      count if link.nil? || count.positive?
    end

    # Some rows' count of a number over the window before, only while it
    # counted before the window began; nil otherwise. A level's is where it
    # stood as the window began, so its change is the one since then.
    def previous(number, some)
      before = totals_window.span_before
      first = counts.first_day(number.key, some.map(&:key))
      return unless before && first && first < totals_window.span.first

      day_before = totals_window.span.first - 1
      some.sum { |row| counts.sum(number.key, row.key, number.level? ? day_before..day_before : before) }
    end
  end
end
