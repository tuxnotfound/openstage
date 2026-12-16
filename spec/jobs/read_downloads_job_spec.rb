require "rails_helper"

RSpec.describe ReadDownloadsJob do
  let(:json) { { "Content-Type" => "application/json" } }

  it "reads a project's downloads, and nothing for one whose package was cleared or that is gone" do
    repo = create(:github_repo, npm_package: "tool")
    stub_request(:get, %r{\Ahttps://api\.npmjs\.org/downloads/range/.+/tool\z}).to_return(status: 200, headers: json, body: { downloads: [] }.to_json)
    stub_request(:get, "https://api.npmjs.org/downloads/point/last-week/tool").to_return(status: 200, headers: json, body: { downloads: 9 }.to_json)

    described_class.perform_now(repo.id)
    expect(repo.reload.npm_week_downloads).to eq(9)

    repo.update!(npm_package: nil)
    expect { described_class.perform_now(repo.id) }.not_to raise_error
    expect { described_class.perform_now(0) }.not_to raise_error
  end
end
