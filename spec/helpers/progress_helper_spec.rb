require "rails_helper"

RSpec.describe ProgressHelper, type: :helper do
  describe "#progress_ago" do
    it "says how long ago a day was, in the unit that reads best" do
      today = Date.new(2026, 10, 15)

      expect([ 0, 1, 5, 20, 90 ].map { |days| helper.progress_ago(today - days, today) })
        .to eq([ "today", "yesterday", "5 days ago", "3 weeks ago", "3 months ago" ])
    end
  end

  describe "#progress_spark_bars" do
    # Each bar as [its middle, its width].
    def bars(d)
      d.scan(/M([\d.]+) [\d.]+h([\d.]+)/).map { |left, width| [ (left.to_f + (width.to_f / 2)).round(2), width.to_f ] }
    end

    it "draws a bar per week with commits, every card on the 52 weeks' grid, this week at the right" do
      year = bars(helper.progress_spark_bars([ 2 ] + Array.new(50, 0) + [ 3 ]))
      young = bars(helper.progress_spark_bars([ 1, 0, 4 ]))

      # A week is 400 / 52 wide: the first bar's middle at half of one, the
      # last's at 51 and a half.
      expect(year.map(&:first)).to match([ be_within(0.02).of(3.85), be_within(0.02).of(396.15) ])
      expect(young.map(&:first)).to match([ be_within(0.02).of(380.77), be_within(0.02).of(396.15) ])
      expect((year + young).map(&:last).uniq.size).to eq(1)
    end
  end

  describe "#project_class" do
    it "colours the first ten projects by rank and no project in ink, and gives the rest no class" do
      expect([ 0, 9, 10, nil ].map { |rank| helper.project_class(rank) }).to eq([ "os-project-1", "os-project-10", nil, "os-project-none" ])
    end
  end
end
