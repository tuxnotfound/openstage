require "rails_helper"

RSpec.describe NpmDownloadsGateway do
  let(:json) { { "Content-Type" => "application/json" } }

  it "reads the downloads over the last week npm counted, 0 for a package it does not know" do
    stub_request(:get, "https://api.npmjs.org/downloads/point/last-week/@scope/tool")
      .to_return(status: 200, headers: json, body: { downloads: 12_480, package: "@scope/tool" }.to_json)
    stub_request(:get, "https://api.npmjs.org/downloads/point/last-week/none").to_return(status: 404, headers: json, body: { error: "not found" }.to_json)

    expect(described_class.last_week("@scope/tool")).to eq(12_480)
    expect(described_class.last_week("none")).to eq(0)
  end

  it "reads each day's downloads between two days, none for a package it does not know" do
    stub_request(:get, "https://api.npmjs.org/downloads/range/2026-12-01:2026-12-02/tool")
      .to_return(status: 200, headers: json, body: { downloads: [ { day: "2026-12-01", downloads: 40 }, { day: "2026-12-02", downloads: 0 } ] }.to_json)
    stub_request(:get, "https://api.npmjs.org/downloads/range/2026-12-01:2026-12-02/none").to_return(status: 404, headers: json, body: "{}")

    expect(described_class.daily("tool", from: Date.new(2026, 12, 1), to: Date.new(2026, 12, 2)))
      .to eq([ { day: Date.new(2026, 12, 1), downloads: 40 }, { day: Date.new(2026, 12, 2), downloads: 0 } ])
    expect(described_class.daily("none", from: Date.new(2026, 12, 1), to: Date.new(2026, 12, 2))).to eq([])
  end
end
