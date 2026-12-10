module ProgressChart
  # Every chart page's chart: a line per project and number on a window's
  # points, in the project's colour and its number's line style, and bars
  # for a number drawn in bars (Progress::Numbers::Number#bars?), each
  # project's part stacked on the parts of those above it in the table
  # (Stack). The browser gives a number with lines its style by its place in
  # its own line order among those with lines (the first solid, the second
  # dotted, the third dashed); the server's first paint, by its place among
  # the numbers drawn. With two or three numbers that have lines, each is
  # drawn on its own axis, rounded up from its peak in the window, its
  # projects on one scale so they still compare, and every gridline names
  # each number's value beside its line's sample; with one, the axis is
  # that number's own. Bars alone fill the chart on their stacks' own axis;
  # under lines, as the landing's sample draws commits, they keep the foot
  # of the chart to themselves (FOOT), the tallest stack its full height,
  # and the lines draw above them. Bars set the points in from the chart's
  # edges by half a step, so the first and last stand whole.
  # The tooltip keeps the real numbers (CompareTips). The shipped and
  # published entries its page lists sit on the lines (Marks). The words
  # are CompareNote's.
  class Compare
    WIDTH = Trend::WIDTH
    HEIGHT = Trend::HEIGHT
    PEAK = 100.0
    # The bars' share of the chart's height under lines, and the room
    # between them and the lines' foot.
    FOOT = 0.24
    GAP = 0.06

    # rank: its row's place in the table; color_class: the class it wears
    # (Palette), nil past the palette; number: a Progress::Numbers::Number;
    # values: one per point; total: its count over the window's days. Without
    # a colour or a total it draws no line. start: the point it starts on, its
    # number's first for its project, so it never says zero for the days
    # before it counted.
    Line = Data.define(:repo, :name, :rank, :color_class, :number, :values, :total, :start) do
      def initialize(start: 0, **fields)
        super
      end
    end
    # A gridline, top percent from the chart's top: value, its number's on a
    # chart of one number; values, each number's on a chart that compares
    # them, as [key, words] in the pages' order.
    Tick = Data.define(:value, :top, :values) do
      def initialize(values: [], **fields)
        super
      end
    end

    # numbers: the numbers drawn, in line order. average: each point a 7-day
    # average. lone: one project's page. per: what a line's row is, "project"
    # or, on analytics, "page". currency: the one a money number is in.
    # builder: the builder's own view, the only one with a note.
    attr_reader :window, :numbers, :every_line, :lone, :per, :currency, :builder

    delegate :aria_label, :none, to: :words
    delegate :tips, :columns, to: :tooltip

    # beside: Lines of the numbers the tooltip shows beside those drawn, for
    # the projects that show them; they draw no path, set no peak or scale
    # and name nothing in the note. items: the TallyService::Items the page
    # lists, which the chart marks.
    def initialize(window:, lines:, numbers:, beside: [], items: [], average: false, lone: false, per: "project", currency: nil, builder: false)
      @window = window
      @every_line = lines
      @beside = beside
      @items = items
      @numbers = numbers
      @average = average
      @lone = lone
      @per = per
      @currency = currency
      @builder = builder
    end

    # Why a number drawn has no line, for its builder. A visitor reads a
    # number's value on its toggle.
    def note
      words.note if builder
    end

    # The lines with anything in the window and a colour: a project past the
    # palette has none, and draws no line.
    def lines
      @lines ||= every_line.select { |line| line.color_class && line.total.positive? }
    end

    # The numbers drawn that have lines or bars, in the pages' order.
    def lined
      @lined ||= Progress::Numbers::ALL.select { |number| lines.any? { |line| line.number == number } }
    end

    # Of those, the ones drawn in lines.
    def curved
      @curved ||= lined.reject(&:bars?)
    end

    # Whether the numbers drawn in lines each have an axis of their own.
    def indexed?
      curved.size > 1
    end

    # Where the lines' foot stands in the chart, in its units: over the bars
    # when it has both.
    def base
      split? ? HEIGHT * (1 - FOOT - GAP) : HEIGHT
    end

    def average?
      @average
    end

    # [d, color class, number's key, repo, start, bars?]: the bars first, the
    # foot's part first, so the lines draw over them; then the later numbers
    # in line order, and each number's busiest line last, so it draws on top.
    def paths
      bars = stack.paths(x: method(:x), y: method(:bar_y), width: Bars.width(WIDTH.to_f / window.buckets.size)).map do |line, d|
        [ d, line.color_class, line.number.key, line.repo, line.start, true ]
      end
      bars + curves.sort_by { |line| [ -numbers.index(line.number).to_i, line.values.sum ] }.map do |line|
        [ path_of(line), line.color_class, line.number.key, line.repo, line.start, false ]
      end
    end

    # None without a line, so an empty chart suggests no scale. Comparing
    # numbers, each on its own axis, a gridline carries each one's value.
    # Bars under lines have none: the tooltip gives their values.
    def ticks
      return [] if lines.empty?
      if indexed?
        return [ PEAK / 2, PEAK ].each_with_index.map do |share, i|
          Tick.new(value: nil, top: top(share), values: curved.map { |number| [ number.key, words.tick(number, axes.fetch(number)[i]) ] })
        end
      end

      scaled = curved.first || lined.first
      scale.drop(1).map { |value| Tick.new(value: words.tick(scaled, value), top: top(value)) }
    end

    # The first point, the middle one and the last, under the chart: today
    # while the window runs.
    def axis
      buckets = window.buckets
      last = window.running? ? "Today" : window.labels.axis(buckets.last)
      return [ window.labels.axis(buckets.first), last ] if buckets.size < 3

      [ window.labels.axis(buckets.first), window.labels.axis(buckets[buckets.size / 2]), last ]
    end

    def marks
      @marks ||= Marks.new(self, @items).all
    end

    # Where a line stands at a point, or the top of a project's part of a
    # bar, as [left, top] in percent of the chart from its top left; on the
    # axis without a line; on the lines' foot for anything but a line where
    # bars stand under lines.
    def spot(index, line = nil)
      height = if line && !line.number.bars? then y(line.number, line.values[index])
      elsif split? || line.nil? then base
      else bar_y(stack.top(line, index))
      end
      [ pct(x(index)), (100.0 * height / HEIGHT).round(2) ]
    end

    # Where a point stands across the chart, in its units: bars set every
    # point in from the edges by half a step.
    def x(index)
      count = window.buckets.size
      return WIDTH * (index + 0.5) / count if stack.any?

      count == 1 ? WIDTH / 2.0 : index * WIDTH.to_f / (count - 1)
    end

    private

    def words
      @words ||= CompareNote.new(self)
    end

    def tooltip
      @tooltip ||= CompareTips.new(self, beside: @beside, words: words)
    end

    # A curve through each point from its start (Curve): a number that began
    # on the last day shows as a dot.
    def path_of(line)
      Curve.d((line.start...line.values.size).map { |i| [ x(i), y(line.number, line.values[i]) ] })
    end

    # The lines with a colour drawn in bars, as they stack.
    def stack
      @stack ||= Stack.new(lines.select { |line| line.number.bars? })
    end

    def curves
      @curves ||= lines.reject { |line| line.number.bars? }
    end

    def split?
      stack.any? && curves.any?
    end

    # A value's height: against its number's own axis when the chart compares numbers.
    def y(number, value)
      share = indexed? ? PEAK * value / axes.fetch(number).last : value
      base * (1 - (share / ceiling))
    end

    # A stack's height: on the chart's axis alone, or, under lines, in the
    # foot kept for the bars, which the tallest fills.
    def bar_y(value)
      return HEIGHT * (1 - (value / ceiling)) unless split?

      HEIGHT - (HEIGHT * FOOT * value / [ stack.totals.max.to_f, 1 ].max)
    end

    # Each number's gridlines when the chart compares numbers, its middle
    # and its top: two round steps over its peak (Scale.two_steps), whole
    # counts unless averaged.
    def axes
      @axes ||= curved.to_h { |number| [ number, Scale.two_steps(peak(number), whole: !average?) ] }
    end

    # A number's highest value in the window, over every project.
    def peak(number)
      lines.select { |line| line.number == number }.flat_map(&:values).max.to_f
    end

    # Nice steps over the busiest point of the lines, or with bars alone,
    # over the tallest stack; whole counts unless averaged.
    def scale
      @scale ||= Scale.ticks([ (curves.any? ? curves.flat_map(&:values) : stack.totals).max.to_f, average? ? 1 : 4 ].max)
    end

    def ceiling
      (indexed? ? PEAK : scale.last) * Trend::HEADROOM
    end

    # A gridline's place, on the lines' axis over any bars.
    def top(value)
      (base / HEIGHT * (100.0 - (100.0 * value / ceiling))).round(2)
    end

    def pct(value)
      (100.0 * value / WIDTH).round(2)
    end
  end
end
