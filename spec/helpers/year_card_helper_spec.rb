require "rails_helper"

RSpec.describe YearCardHelper, type: :helper do
  describe "#year_card_lines" do
    let(:theme) { YearCardHelper::THEMES[:dark] }

    it "lays the stage's lines over the card, each in its project's colour" do
      chart = instance_double(ProgressChart::Compare, paths: [
        [ "M0 280 L1000 280", "os-project-none", "commits", "b/alone", 0 ],
        [ "M0 280 L500 140 L1000 0", "os-project-1", "commits", "b/app", 0 ]
      ])

      lines = helper.year_card_lines(chart, theme: theme, width: 1200, height: 630, top: 40)

      expect(lines).to eq([ [ "M0.0 630.0 L1200.0 630.0", theme.ink ], [ "M0.0 630.0 L600.0 335.0 L1200.0 40.0", theme.projects[0] ] ])
    end

    it "draws nothing without a chart" do
      expect(helper.year_card_lines(nil, theme: theme, width: 1200, height: 630)).to eq([])
    end
  end
end
