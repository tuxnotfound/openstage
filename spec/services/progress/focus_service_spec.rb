require "rails_helper"
require "support/progress_data"

RSpec.describe Progress::FocusService do
  include ProgressData

  let(:user) { create(:user) }

  before do
    seed_progress_data(user)
    travel_to ProgressData::TODAY
  end

  it "gathers one project's page, its card and the others" do
    service = described_class.new(user: user, slug: "Trained-On", range: "90d")

    expect(service.call).to be(true)
    expect(service.project.repo).to eq(progress_repo(4))
    expect(service.page.section.selected.map(&:name)).to eq([ "trained-on" ])
    expect(service.card.repo).to eq(progress_repo(4))
    expect(service.others.map(&:repo)).not_to include(progress_repo(4))
    expect(service.highlights).to eq(user.entries.highlights.where(repo_name: progress_repo(4)).count)
    expect(service.first_commit).to eq(user.entries.commits.where(repo_name: progress_repo(4)).minimum(:occurred_at))
  end

  it "lists its Details for visitors, with no count of its commits and no time taken from them while its builder hides them" do
    repo = create(:github_repo, user: user, full_name: progress_repo(4), name: "trained-on", homepage: "https://trained.example", stars_count: 12)
    service = described_class.new(user: user, slug: "trained-on").tap(&:call!)
    first = service.first_commit.to_date.strftime("%b %-d, %Y")
    expect(service.facts.map(&:to_h)).to eq([ { label: "Commits, all time", value: service.project.commits }, { label: "First commit", value: first },
                                              { label: "Shipped and published", value: service.highlights }, { label: "Stars on GitHub", value: 12 },
                                              { label: "Website", value: "trained.example" } ])
    expect(service.last_commit).to eq(service.card.last_commit)

    repo.update!(hidden_numbers: [ "commits" ])
    service = described_class.new(user: user, slug: "trained-on").tap(&:call!)
    expect(service.facts.map(&:label)).to eq([ "Shipped and published", "Stars on GitHub", "Website" ])
    expect(service.last_commit).to be_nil
    # Its share card still reads it: share cards keep their commits for now.
    expect(service.first_commit).to be_present
  end

  it "lists its weekly downloads beside its stars, each while it has any and its builder shows it" do
    repo = create(:github_repo, user: user, full_name: progress_repo(4), name: "trained-on", stars_count: 12, npm_package: "trained-on", npm_week_downloads: 12_480)
    labels = -> { described_class.new(user: user, slug: "trained-on").tap(&:call!).facts.to_h { |fact| [ fact.label, fact.value ] } }

    expect(labels.call.slice("Stars on GitHub", "Weekly downloads on npm")).to eq("Stars on GitHub" => 12, "Weekly downloads on npm" => 12_480)

    repo.update!(hidden_numbers: [ "stars" ], npm_week_downloads: 0)
    expect(labels.call.keys).not_to include("Stars on GitHub", "Weekly downloads on npm")
  end

  it "counts the commits of each other builder on the repo who shows them, the ones who hide them last" do
    ada = create(:user, username: "ada")
    create(:github_repo, user: ada, full_name: progress_repo(4), name: "trained-on", hidden_numbers: [ "commits" ])
    3.times { create(:entry, user: ada, repo_name: progress_repo(4)) }
    zed = create(:user, username: "zed")
    create(:entry, user: zed, repo_name: progress_repo(4))

    co_builders = described_class.new(user: user, slug: "trained-on").tap(&:call!).co_builders

    expect(co_builders.map { |co| [ co.user.username, co.commits ] }).to eq([ [ "zed", 1 ], [ "ada", nil ] ])
  end

  it "refuses a name that is no project on the page" do
    service = described_class.new(user: user, slug: "nope")

    expect(service.call).to be(false)
    expect(service.errors[:slug]).to be_present
  end

  it "refuses without a builder or a name" do
    expect(described_class.new(slug: "openstage").call).to be(false)
    expect(described_class.new(user: user).call).to be(false)
  end
end
