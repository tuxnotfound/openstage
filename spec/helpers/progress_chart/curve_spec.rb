require "rails_helper"

RSpec.describe ProgressChart::Curve do
  # Every command's last pair, the point it ends on.
  def vertices(d)
    d.scan(/[MLCS]([^MLCS]*)/).map { |(pairs)| pairs.split.last(2).map(&:to_f) }
  end

  # Every y a path names: its points' and its control points'.
  def heights(d)
    d.scan(/-?[\d.]+ (-?[\d.]+)/).flatten.map(&:to_f)
  end

  it "passes through every point, a curve to each after the first" do
    points = [ [ 0, 280 ], [ 100, 140 ], [ 200, 200 ], [ 300, 28 ] ]
    d = described_class.d(points)

    expect(d).to start_with("M0 280 C")
    expect(d.scan(/[CS]/)).to eq(%w[C S S])
    expect(vertices(d)).to eq(points.map { |x, y| [ x.to_f, y.to_f ] })
  end

  # A control point past its two ends would let the curve bend past them:
  # under the chart's foot after a zero, or over a peak it did not reach.
  it "never bends past a value: each curve stays between its two points' heights" do
    points = [ [ 0, 280 ], [ 100, 20 ], [ 200, 280 ], [ 300, 280 ], [ 400, 100 ], [ 500, 90 ] ]
    d = described_class.d(points)
    controls = d.split(/[CS]/).drop(1).map { |part| heights(part)[0..-2] }
    firsts = [ heights(d.split("C").last)[0] ] + controls.drop(1).each_with_index.map { |_, i| (2 * points[i + 1][1]) - controls[i].last }

    points.each_cons(2).each_with_index do |((_, from), (_, to)), i|
      low, high = [ from, to ].minmax
      expect([ firsts[i], controls[i].last ]).to all(be_between(low - 0.01, high + 0.01))
    end
  end

  it "stays flat along a flat run, and turns flat on a peak" do
    d = described_class.d([ [ 0, 200 ], [ 100, 200 ], [ 200, 100 ], [ 300, 200 ] ])

    expect(d).to start_with("M0 200 C33.33 200 66.67 200 100 200")
    expect(d).to include("S166.67 100 200 100")
  end

  it "draws a lone point as a dot, and nothing for none" do
    expect(described_class.d([ [ 500, 140 ] ])).to eq("M500 140 L500 140")
    expect(described_class.d([])).to eq("")
  end

  it "ends a line on its last point, set in from the edge where bars set it, and nowhere on its foot" do
    expect(described_class.end_at(described_class.d([ [ 16.67, 140 ], [ 983.33, 70 ] ]), 1000, 280)).to eq([ 98.33, 25.0 ])
    expect(described_class.end_at("M0 140 C333.33 140 666.67 196 1000 196", 1000, 280, 196)).to be_nil
  end
end
