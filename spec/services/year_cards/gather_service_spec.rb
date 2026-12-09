require "rails_helper"

RSpec.describe YearCards::GatherService do
  let(:user) { create(:user, time_zone: "Europe/Lisbon") }
  let(:lisbon) { Time.find_zone("Europe/Lisbon") }

  before do
    stub_request(:get, %r{\Ahttps://avatars\.githubusercontent\.com/}).to_return(status: 404)
    create(:github_repo, user: user, full_name: "builder/app")
    20.times { |i| create(:entry, user: user, repo_name: "builder/app", occurred_at: lisbon.local(2026, 3, 1 + i, 21)) }
  end

  it "draws the stage's 12-month chart in December, commits alone" do
    travel_to lisbon.local(2026, 12, 2, 12)
    stage = Progress::ChartService.new(user: user, range: "12m", show: %w[commits])
    stage.call
    service = described_class.new(user: user, year: 2026)

    expect(service.call).to be(true)
    expect(service.chart.paths).to be_present
    expect(service.chart.paths).to eq(stage.chart.paths)
  end

  it "keeps drawing its year, by month, once the next one begins" do
    travel_to lisbon.local(2027, 1, 15, 12)
    service = described_class.new(user: user, year: 2026)

    expect(service.call).to be(true)
    buckets = service.chart.window.buckets
    expect([ buckets.first.first, buckets.last.last, buckets.size ]).to eq([ Date.new(2026, 3, 1), Date.new(2026, 12, 31), 10 ])
  end
end
