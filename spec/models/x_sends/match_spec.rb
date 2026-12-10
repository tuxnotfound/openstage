require "rails_helper"

RSpec.describe XSends::Match do
  let(:sent) do
    "Shipnote's notes can now be scheduled. Pick a day and an hour, and readers get the note then, in their own time zone. " \
      "Next up: a weekly digest."
  end
  let(:match) { described_class.new(sent) }

  it "finds the draft as sent, with a link added, or with words changed" do
    expect(match.match?(sent)).to be(true)
    expect(match.match?("#{sent} https://shipnote.app")).to be(true)
    expect(match.match?("Shipnote notes can be scheduled now! Pick the day and hour, readers get it in their own time zone.")).to be(true)
  end

  it "finds the draft cut down to fit X" do
    expect(match.match?("Shipnote's notes can now be scheduled. Pick a day and an hour, and readers get the note then")).to be(true)
  end

  it "does not take another post, or a short one with a few of its words" do
    expect(match.match?("Spent the day on invoices for Tallybook. Due dates finally show in your own time zone.")).to be(false)
    expect(match.match?("Shipnote notes, scheduled")).to be(false)
  end

  it "finds a typed entry's one line in a post that has every word of it" do
    line = described_class.new("Shipped dark mode\n\nhttps://shipnote.app")
    expect(line.match?("Shipped dark mode for Shipnote today")).to be(true)
    expect(line.match?("Dark mode is next")).to be(false)
  end

  it "never takes a post for what was sent with no word of three letters" do
    expect(described_class.new("v2 is up").match?("v2 is up")).to be(false)
  end
end
