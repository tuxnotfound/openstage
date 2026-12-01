require "rails_helper"

RSpec.describe YearCards::GatherService do
  let(:user) { create(:user, time_zone: "Europe/Lisbon") }
  let(:lisbon) { Time.find_zone("Europe/Lisbon") }

  before do
    stub_request(:get, %r{\Ahttps://avatars\.githubusercontent\.com/}).to_return(status: 404)
    create(:github_repo, user: user, full_name: "builder/app")
    20.times { |i| create(:entry, user: user, repo_name: "builder/app", occurred_at: lisbon.local(2026, 3, 1 + i, 21)) }
  end

  # The chart starts at the week of the first commit, February 23, as the
  # stage's does; up to the week of November 23 that is 40 weeks.
  def gather
    service = described_class.new(user: user, year: 2026)
    expect(service.call).to be(true)
    service.facts
  end

  it "counts the running week's commits in the year but leaves the week off the chart" do
    travel_to lisbon.local(2026, 12, 1, 12)
    3.times { |i| create(:entry, user: user, repo_name: "builder/app", occurred_at: lisbon.local(2026, 11, 30, 9 + i)) }

    facts = gather

    expect(facts.commits).to eq(23)
    expect(facts.shares.first.weeks.sum).to eq(20)
    expect(facts.shares.first.weeks.size).to eq(40)
  end

  it "keeps a week on the chart from its Sunday, when it is whole" do
    travel_to lisbon.local(2026, 11, 29, 12)
    create(:entry, user: user, repo_name: "builder/app", occurred_at: lisbon.local(2026, 11, 29, 9))

    weeks = gather.shares.first.weeks

    expect(weeks.size).to eq(40)
    expect(weeks.last).to eq(1)
  end
end
