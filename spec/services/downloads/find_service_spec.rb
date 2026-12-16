require "rails_helper"

RSpec.describe Downloads::FindService do
  let(:json) { { "Content-Type" => "application/json" } }
  let(:user) { create(:user) }
  let!(:repo) { create(:github_repo, user: user, name: "tool", full_name: "me/tool") }

  before { create(:entry, user: user, repo_name: repo.full_name) }

  def find
    described_class.new(user: user, tokens: GithubExtras::Tokens.new(user)).tap(&:call!)
  end

  def manifest(full_name, body)
    stub_request(:get, "https://api.github.com/repos/#{full_name}/contents/package.json")
      .to_return(status: 200, headers: json, body: { content: Base64.encode64(body.to_json), encoding: "base64" }.to_json)
  end

  def on_npm(name, repository)
    stub_request(:get, "https://registry.npmjs.org/#{name}/latest").to_return(status: 200, headers: json, body: { name: name, repository: repository }.to_json)
  end

  it "takes the name in the repo's package.json when npm says the package comes from this repo, and reads it at once" do
    manifest("me/tool", name: "@me/tool")
    on_npm("@me/tool", { type: "git", url: "git+https://github.com/Me/tool.git" })

    expect { find }.to have_enqueued_job(ReadDownloadsJob).with(repo.id)
    expect(repo.reload.values_at(:npm_package, :npm_typed)).to eq([ "@me/tool", false ])
    expect(repo.npm_found_at).to be_within(1.minute).of(Time.current)
  end

  it "takes no package that is private, from another repo, or not on npm, and none from a repo without package.json" do
    { "private" => { name: "tool", private: true }, "fork" => { name: "tool-fork" }, "gone" => { name: "gone" } }.each do |name, body|
      other = create(:github_repo, user: user, name: name, full_name: "me/#{name}")
      create(:entry, user: user, repo_name: other.full_name)
      manifest(other.full_name, body)
    end
    on_npm("tool-fork", "github:them/tool")
    stub_request(:get, "https://registry.npmjs.org/gone/latest").to_return(status: 404, headers: json, body: "{}")
    stub_request(:get, "https://api.github.com/repos/me/tool/contents/package.json").to_return(status: 404, headers: json, body: "{}")

    expect { find }.not_to have_enqueued_job(ReadDownloadsJob)
    expect(user.github_repos.pluck(:npm_package)).to all(be_nil)
    expect(user.github_repos.where(npm_found_at: nil)).to be_empty
  end

  it "looks again only after a week, never at a package its builder named, nor at a project off the stage" do
    repo.update!(npm_found_at: 6.days.ago)
    typed = create(:github_repo, user: user, full_name: "me/typed", npm_typed: true)
    hidden = create(:github_repo, user: user, full_name: "me/hidden", included: false)
    [ typed, hidden ].each { |each| create(:entry, user: user, repo_name: each.full_name) }

    find
    expect(a_request(:get, /api\.github\.com/)).not_to have_been_made

    repo.update!(npm_found_at: 8.days.ago)
    manifest("me/tool", name: "tool")
    on_npm("tool", "https://github.com/me/tool")
    find
    expect(repo.reload.npm_package).to eq("tool")
  end

  it "forgets the downloads of a package the repo no longer names, and keeps them while it names the same one" do
    repo.update!(npm_package: "tool", npm_week_downloads: 80, npm_found_at: 8.days.ago)
    repo.npm_download_days.create!(day: Date.current - 2, downloads: 10)
    manifest("me/tool", name: "tool")
    on_npm("tool", "github:me/tool")

    expect { find }.not_to have_enqueued_job(ReadDownloadsJob)
    expect(repo.reload.npm_week_downloads).to eq(80)
    expect(repo.npm_download_days.count).to eq(1)

    repo.update!(npm_found_at: 8.days.ago)
    stub_request(:get, "https://api.github.com/repos/me/tool/contents/package.json").to_return(status: 404, headers: json, body: "{}")
    find
    expect(repo.reload.values_at(:npm_package, :npm_week_downloads)).to eq([ nil, nil ])
    expect(repo.npm_download_days.count).to eq(0)
  end

  it "passes over a project while npm is down, to look at it next sync, and goes on with the others" do
    other = create(:github_repo, user: user, name: "app", full_name: "me/app")
    create(:entry, user: user, repo_name: other.full_name)
    manifest("me/tool", name: "tool")
    stub_request(:get, "https://registry.npmjs.org/tool/latest").to_return(status: 503, headers: json, body: "{}")
    manifest("me/app", name: "app")
    on_npm("app", "github:me/app")

    find

    expect(repo.reload.npm_found_at).to be_nil
    expect(other.reload.npm_package).to eq("app")
  end
end
