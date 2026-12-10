module ProgressChart
  # Bars as SVG draws them, as the landing's sample draws commits: at each
  # point, each project's part stacked on the parts of the projects under
  # it, in a path per project of a rectangle per point where it has any.
  # Each part leaves a hairline under it, so the parts of a stack read apart.
  module Bars
    module_function

    # A bar's width: its share of the step from one point to the next, and
    # its widest, in the chart's units.
    SHARE = 0.62
    WIDEST = 30.0
    HAIRLINE = 0.8

    # Each row's top at each point: its value over the sum of the rows'
    # under it. rows: each one's values per point, the foot's first.
    def tops(rows)
      under = nil
      rows.map { |values| under = values.each_with_index.map { |value, i| value.to_f + (under ? under[i] : 0.0) } }
    end

    def width(step)
      [ step * SHARE, WIDEST ].min
    end

    # A row's parts: a rectangle per point from the top of the row under
    # it (under; nil for the foot's row) to its own. x: a point's middle;
    # y: a stack's height in the chart.
    def d(tops, under, x:, y:, width:)
      tops.each_index.filter_map do |i|
        low = under ? under[i] : 0.0
        next unless tops[i] > low

        top = y.call(tops[i])
        tall = [ y.call(low) - top - HAIRLINE, 1 ].max
        "M#{Curve.num(x.call(i) - (width / 2))} #{Curve.num(top)}h#{Curve.num(width)}v#{Curve.num(tall)}h#{Curve.num(-width)}Z"
      end.join
    end
  end
end
