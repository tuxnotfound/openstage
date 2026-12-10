module ProgressChart
  # The tooltip of a chart filter's chart (Compare), with the real numbers:
  # a column per number with lines or bars (tips), each followed by the
  # numbers that sit beside it (Progress::Numbers.beside), which draw
  # nothing, where a project with its lines shows them, so a column no
  # project fills never shows; and a strip per point, from halfway to the
  # point before to halfway to the next, with a row per project with
  # anything at the point.
  class CompareTips
    # values: one per column of the tooltip (tips); "–" where the project
    # shows none of it.
    Row = Data.define(:repo, :name, :color_class, :values)
    Column = Data.define(:left, :width, :mark, :title, :rows)

    # beside: the chart's Lines of the numbers shown beside those drawn;
    # words: its CompareNote.
    def initialize(chart, beside:, words:)
      @chart = chart
      @beside = beside
      @words = words
    end

    def tips
      @tips ||= chart.lined.flat_map { |number| [ number, *Progress::Numbers.beside(number).select { |other| shown_beside?(number, other) } ] }
    end

    def columns
      buckets = chart.window.buckets
      buckets.map { |bucket| column(bucket, buckets.size) }
    end

    private

    attr_reader :chart, :beside, :words

    # Whether a project with lines of a number shows another beside it.
    def shown_beside?(number, other)
      repos = chart.lines.select { |line| line.number == number }.map(&:repo)
      beside.any? { |line| line.number == other && repos.include?(line.repo) }
    end

    def column(bucket, count)
      i = bucket.index
      from = i.zero? ? 0 : (x(i - 1) + x(i)) / 2
      to = i == count - 1 ? Compare::WIDTH : (x(i) + x(i + 1)) / 2
      Column.new(left: pct(from), width: pct(to - from), mark: (100.0 * (x(i) - from) / (to - from)).round(1),
                 title: "#{chart.window.labels.bucket_title(bucket)}#{words.averaged}", rows: rows_at(i))
    end

    # A row per project with anything at the point, in the table's order:
    # by rank, after the builder's own page (analytics' one row with none).
    def rows_at(index)
      projects = chart.lines.select { |line| line.values[index].positive? }.map { |line| [ line.repo, line.name, line.rank, line.color_class ] }.uniq
      projects.sort_by { |_, name, rank| [ rank || -1, name ] }.map do |repo, name, _rank, color_class|
        Row.new(repo: repo, name: name, color_class: color_class, values: tips.map { |number| value_at(repo, number, index) })
      end
    end

    def value_at(repo, number, index)
      line = (chart.every_line + beside).find { |each| each.repo == repo && each.number == number }
      line ? words.amount(number, line.values[index]) : "–"
    end

    def x(index)
      chart.x(index)
    end

    def pct(value)
      (100.0 * value / Compare::WIDTH).round(2)
    end
  end
end
