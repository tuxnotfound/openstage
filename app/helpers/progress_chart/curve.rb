module ProgressChart
  # A chart's line through its points as SVG draws it: a cubic curve between
  # each two points, with tangents that keep it between their two heights
  # (Steffen's monotone method). It passes through every value and never
  # bends past one: never under zero, never over a peak the data did not
  # reach. Its points are evenly spaced, so each curve after the first
  # starts with the last one's second control point mirrored, which S
  # writes with two pairs. Every pair is "x y", so a reader of the path
  # can scale its pairs (YearCardHelper) and read each vertex as a
  # command's last pair (pathTops, in the browser).
  module Curve
    module_function

    # points: [x, y] pairs, left to right. A lone point repeats, as a path
    # of one vertex draws nothing: it shows as a dot.
    def d(points)
      return "" if points.empty?
      return "M#{pair(points.first)} L#{pair(points.first)}" if points.one?

      slopes = tangents(points)
      segments = points.each_cons(2).each_with_index.map do |(from, to), i|
        third = (to[0] - from[0]) / 3.0
        second = [ to[0] - third, to[1] - (slopes[i + 1] * third) ]
        next "S#{pair(second)} #{pair(to)}" if i.positive?

        "C#{pair([ from[0] + third, from[1] + (slopes[i] * third) ])} #{pair(second)} #{pair(to)}"
      end
      "M#{pair(points.first)} #{segments.join(' ')}"
    end

    # The ground under a line: its path, closed down to the chart's foot, as
    # groundOf does in the browser.
    def ground(d, height)
      numbers = d.scan(/-?[\d.]+/)
      return "" if numbers.size < 2

      "#{d} L#{numbers[-2]} #{height} L#{numbers.first} #{height} Z"
    end

    # Where a line ends, in percent from the chart's left and top: its last
    # point, which bars set half a step in from the chart's edge. nil on its
    # foot (the chart's, or over bars the lines' own), where a line that
    # counts nothing today ends with no dot.
    def end_at(d, width, height, foot = height)
      x, y = d.scan(/-?[\d.]+/).last(2).map(&:to_f)
      [ (100.0 * x / width).round(2), (100.0 * y / height).round(2) ] if y < foot
    end

    # A tangent per point: inside, the gentler of its two sides', none where
    # the line turns; at either end, its one side's.
    def tangents(points)
      slopes = points.each_cons(2).map { |(x0, y0), (x1, y1)| (y1 - y0) / (x1 - x0).to_f }
      inner = slopes.each_cons(2).map do |before, after|
        next 0.0 unless (before * after).positive?

        (before.positive? ? 2 : -2) * [ before.abs, after.abs, (before + after).abs / 4 ].min
      end
      [ slopes.first, *inner, slopes.last ]
    end

    # 12.5 or 12, never 12.0, so the paths stay short.
    def num(value)
      rounded = value.to_f.round(2)
      rounded == rounded.to_i ? rounded.to_i.to_s : rounded.to_s
    end

    def pair(point)
      "#{num(point[0])} #{num(point[1])}"
    end
  end
end
