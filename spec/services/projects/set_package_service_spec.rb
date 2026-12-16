require "rails_helper"

RSpec.describe Projects::SetPackageService do
  let(:json) { { "Content-Type" => "application/json" } }
  let(:repo) { create(:github_repo, name: "tool", full_name: "me/tool") }

  def set(name)
    described_class.new(repo: repo, name: name)
  end

  def on_npm(name, repository)
    stub_request(:get, "https://registry.npmjs.org/#{name}/latest").to_return(status: 200, headers: json, body: { name: name, repository: repository }.to_json)
  end

  it "takes a package npm says comes from this repo, typed or pasted as its npm address, and reads it at once" do
    on_npm("@me/tool", { url: "git+ssh://git@github.com/me/tool.git" })

    expect { set(" https://www.npmjs.com/package/@me/tool/ ").call! }.to have_enqueued_job(ReadDownloadsJob).with(repo.id)
    expect(repo.reload.values_at(:npm_package, :npm_typed)).to eq([ "@me/tool", true ])
  end

  it "says why it refuses a package" do
    on_npm("fork", "github:them/tool")
    on_npm("bare", nil)
    stub_request(:get, "https://registry.npmjs.org/gone/latest").to_return(status: 404, headers: json, body: "{}")
    stub_request(:get, "https://registry.npmjs.org/down/latest").to_return(status: 502, headers: json, body: "{}")

    refusals = { "Not a name" => "Not a name is not a name npm takes.",
                 "gone" => "npm has no package named gone.",
                 "bare" => "npm names no repository for bare, so Openstage cannot tell it comes from me/tool.",
                 "fork" => "npm says fork comes from github:them/tool, not me/tool.",
                 "down" => "npm did not answer. Try again in a minute." }
    refusals.each do |name, message|
      service = set(name)
      expect(service.call).to be(false)
      expect(service.errors.full_messages).to eq([ message ])
    end
    expect(repo.reload.npm_typed).to be(false)
  end

  it "stops counting on a blank name, forgetting the downloads, and keeps Openstage from looking again" do
    repo.update!(npm_package: "tool", npm_week_downloads: 80)
    repo.npm_download_days.create!(day: Date.current - 1, downloads: 9)

    expect { set("").call! }.not_to have_enqueued_job(ReadDownloadsJob)
    expect(repo.reload.values_at(:npm_package, :npm_typed, :npm_week_downloads)).to eq([ nil, true, nil ])
    expect(repo.npm_download_days.count).to eq(0)
  end

  it "keeps the downloads when the same package is saved again" do
    repo.update!(npm_package: "tool", npm_week_downloads: 80)
    on_npm("tool", "github:me/tool")

    expect { set("tool").call! }.not_to have_enqueued_job(ReadDownloadsJob)
    expect(repo.reload.npm_week_downloads).to eq(80)
  end
end
