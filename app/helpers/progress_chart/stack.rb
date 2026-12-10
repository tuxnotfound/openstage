module ProgressChart
  # A chart's bars (Bars) as lines: those of a number drawn in bars, in the
  # order they stack, the table's first at the foot (the builder's own page
  # before any), each one's top at each point, and each point's whole stack.
  # A stage's chart (Compare) and a preview's (Trend) stack them alike.
  class Stack
    attr_reader :lines

    delegate :any?, to: :lines

    # lines: any with a rank, a name and values, one per point.
    def initialize(lines)
      @lines = lines.sort_by { |line| [ line.rank || -1, line.name ] }
    end

    # A line's top at a point: its value over those of the lines under it.
    def top(line, index)
      tops.fetch(lines.index(line))[index]
    end

    def totals
      tops.last || []
    end

    # [line, d] per line, the foot's first. x: a point's middle; y: a stack's
    # height in the chart; width: a bar's.
    def paths(x:, y:, width:)
      lines.each_with_index.map { |line, i| [ line, Bars.d(tops[i], (tops[i - 1] if i.positive?), x: x, y: y, width: width) ] }
    end

    private

    def tops
      @tops ||= Bars.tops(lines.map(&:values))
    end
  end
end
