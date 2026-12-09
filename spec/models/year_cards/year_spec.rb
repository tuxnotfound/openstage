require "rails_helper"

RSpec.describe YearCards::Year do
  def year_of(days)
    described_class.new(year: 2026, days: days, hours: {}, active_days: days.size, launches: 0, posts: 0, shares: [])
  end

  def run(from, count)
    (0...count).to_h { |i| [ Date.new(2026, 1, 1) + from + i, 1 ] }
  end

  describe ".shown_on" do
    it "shows the running year, and in January the one that just ended" do
      expect(described_class.shown_on(Date.new(2026, 12, 2))).to eq(2026)
      expect(described_class.shown_on(Date.new(2026, 2, 1))).to eq(2026)
      expect(described_class.shown_on(Date.new(2027, 1, 31))).to eq(2026)
    end
  end

  describe "#streak" do
    it "is the most days in a row with commits, the later one on a tie" do
      year = year_of(run(0, 3).merge(run(10, 5)).merge(run(20, 5)))

      expect(year.streak).to have_attributes(days: 5, first: Date.new(2026, 1, 21), last: Date.new(2026, 1, 25))
    end

    it "is nil with no commits" do
      expect(year_of({}).streak).to be_nil
    end
  end

  describe "#quiet" do
    it "is the longest stretch between two days with commits, with the commits from the day work came back" do
      year = year_of({ Date.new(2026, 1, 5) => 3, Date.new(2026, 1, 9) => 2, Date.new(2026, 4, 1) => 4, Date.new(2026, 4, 2) => 6 })

      expect(year.quiet).to have_attributes(days: 81, first: Date.new(2026, 1, 10), last: Date.new(2026, 3, 31), after: 10)
    end

    it "never counts the time before the year's first commit" do
      expect(year_of({ Date.new(2026, 9, 1) => 5 }).quiet).to be_nil
    end
  end
end
