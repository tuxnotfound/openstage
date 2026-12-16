require "rails_helper"

RSpec.describe Downloads::ReadService do
  let(:json) { { "Content-Type" => "application/json" } }
  let(:repo) { create(:github_repo, name: "tool", full_name: "me/tool", npm_package: "tool") }

  def stub_days(from, to, days)
    stub_request(:get, "https://api.npmjs.org/downloads/range/#{from.iso8601}:#{to.iso8601}/tool")
      .to_return(status: 200, headers: json, body: { downloads: days.map { |day, count| { day: day.iso8601, downloads: count } } }.to_json)
  end

  before do
    stub_request(:get, "https://api.npmjs.org/downloads/point/last-week/tool").to_return(status: 200, headers: json, body: { downloads: 310 }.to_json)
  end

  it "reads every day since its package's first at its first read, 540 days a read, until a read with no download" do
    yesterday = Date.current - 1
    stub_days(yesterday - 539, yesterday, { yesterday - 539 => 3, yesterday - 1 => 40, yesterday => 0 })
    stub_days(yesterday - 1079, yesterday - 540, { yesterday - 1079 => 0, yesterday - 600 => 0, yesterday - 599 => 2, yesterday - 540 => 5 })
    stub_days(yesterday - 1619, yesterday - 1080, { yesterday - 1619 => 0, yesterday - 1080 => 0 })
    described_class.new(repo: repo).call!

    expect(repo.npm_download_days.order(:day).pluck(:day, :downloads).first(2)).to eq([ [ yesterday - 599, 2 ], [ yesterday - 540, 5 ] ])
    expect(repo.npm_download_days.sum(:downloads)).to eq(50)
    expect(repo.reload.npm_week_downloads).to eq(310)
  end

  it "stops at npm's first day" do
    travel_to Date.new(2015, 6, 2) do
      stub_days(Date.new(2015, 1, 10), Date.new(2015, 6, 1), { Date.new(2015, 1, 10) => 4 })
      described_class.new(repo: repo).call!
    end

    expect(repo.npm_download_days.pluck(:downloads)).to eq([ 4 ])
  end

  it "reads the last 30 days after, which fills in a day npm counted late" do
    yesterday = Date.current - 1
    repo.npm_download_days.create!([ { day: yesterday - 1, downloads: 40 }, { day: yesterday, downloads: 0 } ])
    stub_days(yesterday - 29, yesterday, { yesterday => 55 })
    described_class.new(repo: repo).call!

    expect(repo.npm_download_days.order(:day).pluck(:downloads)).to eq([ 40, 55 ])
  end

  it "reads nothing for a project without a package" do
    repo.update!(npm_package: nil)
    service = described_class.new(repo: repo)

    expect(service.call).to be(false)
    expect(service.errors.full_messages).to eq([ "tool has no npm package." ])
  end
end
