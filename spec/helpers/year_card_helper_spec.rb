require "rails_helper"

RSpec.describe YearCardHelper, type: :helper do
  describe "#year_card_smooth" do
    it "spreads a busy week over the weeks around it, keeping its commits" do
      weeks = helper.year_card_smooth([ 0 ] * 20 + [ 600 ] + [ 0 ] * 20)

      expect(weeks.max).to be_within(1).of(600 / (3 * Math.sqrt(2 * Math::PI)))
      expect(weeks.index(weeks.max)).to eq(20)
      expect(weeks.sum).to be_within(1).of(600)
    end

    it "keeps an even year even" do
      expect(helper.year_card_smooth([ 5 ] * 20)).to all(be_within(0.001).of(5))
    end
  end

  describe "#year_card_lines" do
    let(:theme) { YearCardHelper::THEMES[:dark] }

    def share(weeks, rank)
      YearCards::Year::Share.new(name: "p#{rank}", rank: rank, commits: weeks.sum, weeks: weeks)
    end

    it "curves each line across the box, the highest point at the top" do
      lines = helper.year_card_lines([ share([ 0, 4, 9, 4, 0 ], 0) ], theme: theme, width: 1200, height: 630, top: 40)
      line = lines.first.first

      expect(line).to start_with("M0.0 ")
      expect(line.scan(/C/).size).to eq(4)
      expect(line).to end_with(" 1200.0 #{line[/\AM0\.0 ([\d.]+)/, 1]}")
      expect(line.scan(/[\d.]+/).map(&:to_f).each_slice(2).map(&:last).min).to be >= 40 - 1
    end

    it "draws a one-week year as a level line" do
      line = helper.year_card_lines([ share([ 7 ], 0) ], theme: theme, width: 1200, height: 630, top: 40).first.first

      expect(line).to eq("M0.0 40.0 C200.0 40.0 1000.0 40.0 1200.0 40.0")
    end
  end
end
