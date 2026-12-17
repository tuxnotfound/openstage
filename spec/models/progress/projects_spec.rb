require "rails_helper"

RSpec.describe Progress::Projects do
  let(:user) { create(:user) }

  def projects(pinned: [], today: Date.current)
    described_class.new(user.entries.publicly_counted.without_tooling_noise, pinned: pinned, today: today)
  end

  def commit(repo, time, count: 1)
    count.times { create(:entry, user: user, repo_name: "me/#{repo}", occurred_at: time) }
  end

  it "ranks repos by commits over the last 90 days, then over the 12 months, then of all time, then tagged-only repos by name" do
    commit("launch", Time.zone.local(2026, 12, 1))
    commit("launch", Time.zone.local(2026, 3, 1))
    commit("fix", Time.zone.local(2026, 12, 10))
    commit("spring", Time.zone.local(2026, 6, 1), count: 3)
    commit("old", Time.zone.local(2025, 1, 10), count: 5)
    create(:entry, user: user, source: "manual", entry_type: "milestone", repo_name: "me/z")

    expect(projects(today: Date.new(2026, 12, 16)).all.map { |project| [ project.name, project.commits, project.rank ] })
      .to eq([ [ "launch", 2, 0 ], [ "fix", 1, 1 ], [ "spring", 3, 2 ], [ "old", 5, 3 ], [ "z", 0, 4 ] ])
  end

  it "counts the 90 days from the 90th day back, as the preview does" do
    commit("before", Time.zone.local(2026, 9, 17, 23, 59), count: 2)
    commit("first", Time.zone.local(2026, 9, 18))

    expect(projects(today: Date.new(2026, 12, 16)).all.map(&:name)).to eq(%w[first before])
  end

  it "ranks the projects a builder pinned first, in the order they set, and the rest past the palette, so only pinned ones wear a colour" do
    3.times { create(:entry, user: user, repo_name: "me/busy") }
    2.times { create(:entry, user: user, repo_name: "me/site") }
    create(:entry, user: user, repo_name: "me/calc")

    pinned = projects(pinned: %w[me/calc me/site me/gone]).all
    expect(pinned.map { |project| [ project.name, project.rank ] }).to eq([ [ "calc", 0 ], [ "site", 1 ], [ "busy", 10 ] ])
    expect(pinned.map { |project| ProgressChart::Palette.colored?(project.rank) }).to eq([ true, true, false ])
    expect(projects(pinned: %w[me/gone]).all.map(&:rank)).to eq([ 0, 1, 2 ])
  end

  it "keeps the owner in the name when two repos share one" do
    create(:entry, user: user, repo_name: "me/app")
    create(:entry, user: user, repo_name: "team/app")
    create(:entry, user: user, repo_name: "me/site")

    expect(projects.all.map(&:name)).to eq(%w[me/app site team/app])
    expect(projects.find("me/site").name).to eq("site")
  end

  it "says when each project's commits began and last came, and its entries began, the ones with no project under nil, in the reads that rank them" do
    create(:github_repo, user: user, full_name: "me/quiet", name: "quiet", hidden_numbers: [ "commits" ])
    create(:entry, user: user, repo_name: "me/b", occurred_at: Time.utc(2026, 3, 1))
    create(:entry, user: user, repo_name: "me/b", occurred_at: Time.utc(2026, 2, 1))
    create(:entry, user: user, repo_name: "me/quiet", occurred_at: Time.utc(2025, 5, 1))
    create(:entry, user: user, occurred_at: Time.utc(2025, 6, 1))
    create(:entry, user: user, source: "manual", entry_type: "milestone", repo_name: "me/z", occurred_at: Time.utc(2024, 1, 1))
    create(:entry, user: user, source: "manual", entry_type: "note", occurred_at: Time.utc(2024, 2, 1))
    listed = projects
    reads = 0
    counter = ->(*, payload) { reads += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }

    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { [ listed.all, listed.first_commits, listed.last_commits, listed.first_highlights ] }

    expect(listed.first_commits).to eq("me/b" => Time.utc(2026, 2, 1), "me/quiet" => Time.utc(2025, 5, 1), nil => Time.utc(2025, 6, 1))
    expect(listed.first_commits(shown: true)).to eq("me/b" => Time.utc(2026, 2, 1), nil => Time.utc(2025, 6, 1))
    expect(listed.last_commits).to eq("me/b" => Time.utc(2026, 3, 1), "me/quiet" => Time.utc(2025, 5, 1), nil => Time.utc(2025, 6, 1))
    expect(listed.first_highlights).to eq("me/z" => Time.utc(2024, 1, 1), nil => Time.utc(2024, 2, 1))
    expect(reads).to eq(2)
  end
end
