require "rails_helper"

RSpec.describe YearCards::Persona do
  # A year with `commits` spread one a day from January 1, unless days are given.
  def year(commits: 0, days: nil, hours: {}, launches: 0, posts: 0)
    days ||= (0...commits).to_h { |i| [ Date.new(2026, 1, 1) + (2 * i), 1 ] }
    YearCards::Year.new(year: 2026, days: days, hours: hours, active_days: days.size, launches: launches, posts: posts, shares: [])
  end

  def run(from, count, each: 1)
    (0...count).to_h { |i| [ from + i, each ] }
  end

  def persona(**facts)
    described_class.of(year(**facts))
  end

  it "names a month of days in a row The Marathoner, with the run's dates" do
    days = run(Date.new(2026, 3, 3), 30)

    expect(persona(days: days)).to have_attributes(title: "The Marathoner", tagline: "You built every day for a month or more",
                                                   evidence: "30 days in a row, March 3 to April 1", fact: :streak)
    expect(persona(days: run(Date.new(2026, 3, 3), 29))&.title).not_to eq("The Marathoner")
  end

  it "names eight quiet weeks, then 20 commits, The Comeback Kid" do
    days = { Date.new(2026, 1, 2) => 5 }.merge(run(Date.new(2026, 1, 3) + 56, 4, each: 5))

    expect(persona(days: days)).to have_attributes(title: "The Comeback Kid", evidence: "Nothing for 8 weeks, then 20 commits")
    expect(persona(days: { Date.new(2026, 1, 2) => 5 }.merge(run(Date.new(2026, 1, 3) + 55, 4, each: 5)))&.title).not_to eq("The Comeback Kid")
    expect(persona(days: { Date.new(2026, 1, 2) => 5 }.merge(run(Date.new(2026, 1, 3) + 56, 1, each: 19)))&.title).not_to eq("The Comeback Kid")
  end

  it "names four launches The Serial Shipper" do
    expect(persona(launches: 4)).to have_attributes(title: "The Serial Shipper", evidence: "Shipped 4 times in 2026")
    expect(persona(launches: 3)).to be_nil
  end

  it "names posts with too few commits to read The Storyteller" do
    expect(persona(commits: 19, posts: 4)).to have_attributes(title: "The Storyteller", evidence: "4 posts in 2026", fact: :posts)
    expect(persona(commits: 19, posts: 3)).to be_nil
  end

  it "reads 20 commits or more by their hours" do
    expect(persona(commits: 20, hours: { 23 => 10, 1 => 1, 14 => 9 }))
      .to have_attributes(title: "The Nighthawk", evidence: "11 of 20 commits after 10 PM")
    expect(persona(commits: 20, hours: { 19 => 6, 21 => 4, 14 => 10 }))
      .to have_attributes(title: "The Night Owl", tagline: "Most of your building happens after dark", evidence: "10 of 20 commits between 7 PM and 4 AM")
    expect(persona(commits: 20, hours: { 6 => 6, 14 => 14 })).to have_attributes(title: "The Early Bird", evidence: "6 of 20 commits between 4 AM and 9 AM")
    expect(persona(commits: 20, hours: { 10 => 12, 18 => 8 })).to have_attributes(title: "The Daylighter", evidence: "12 of 20 commits between 9 AM and 6 PM")
    expect(persona(commits: 20, hours: { 10 => 11, 20 => 9 })).to have_attributes(title: "The Double Shift", evidence: "11 commits by day, 9 after 7 PM")
    expect(persona(commits: 19, hours: { 23 => 19 })).to be_nil
  end

  it "takes the first rule that holds, in the week cards' order" do
    days = run(Date.new(2026, 3, 3), 30)

    expect(persona(days: days, launches: 6, hours: { 23 => 30 }).title).to eq("The Marathoner")
    expect(persona(commits: 40, launches: 6, hours: { 23 => 40 }).title).to eq("The Serial Shipper")
  end
end
