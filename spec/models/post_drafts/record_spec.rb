require "rails_helper"

RSpec.describe PostDrafts::Record do
  let(:user) { create(:user, time_zone: "America/New_York") }
  let(:now) { Time.zone.parse("2026-11-30 17:00 UTC") }
  let(:repo) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote", description: "Changelogs your users read.") }
  let(:row) { PostDrafts::Offer::Row.new(repo: repo, commits: 3, since: now - 7.days) }

  def commit(title, at, **attributes)
    create(:entry, user: user, repo_name: repo.full_name, source: "github", entry_type: "shipped", title: title, occurred_at: Time.zone.parse(at), **attributes)
  end

  def stats(additions, deletions, files, languages)
    { additions: additions, deletions: deletions, files_changed: files, languages: languages, stats_fetched_at: Time.current }
  end

  before do
    commit("Initial commit", "2024-03-01 10:00 UTC")
    commit("Widget: show the unread count", "2026-11-25 14:05 UTC", **stats(86, 12, 3, { "Ruby" => 60, "JavaScript" => 38 }))
    commit("fix: widget reads the wrong project", "2026-11-27 09:30 UTC", **stats(4, 1, 1, { "Ruby" => 5 }))
    commit("Email digest: a weekly option", "2026-11-29 22:10 UTC")
    commit("A private note to self", "2026-11-28 10:00 UTC", visibility: "private")
    commit("Merge branch 'main' into digest", "2026-11-28 11:00 UTC")
  end

  it "is the text the test's record() builds, from what a stranger sees, in the builder's zone" do
    record = described_class.new(user, row, now: now)

    expect(record.text).to eq(<<~TEXT)
      Project: shipnote
      About: Changelogs your users read.
      Started: 1 Mar 2024. The period ends on its day 1005. 4 public commits.
      Period: Mon 23 Nov to Mon 30 Nov 2026

      Commits that reached the default branch in the period, oldest first:
      1. Wed 25 Nov, 09:05. Widget: show the unread count (+86 -12 lines, 3 files)
      2. Fri 27 Nov, 04:30. fix: widget reads the wrong project (+4 -1 lines, 1 file)
      3. Sun 29 Nov, 17:10. Email digest: a weekly option

      Languages, most lines first: Ruby, JavaScript
    TEXT
    expect([ record.commits_count, record.period_start, record.period_end ]).to eq([ 3, now - 7.days, now ])
  end

  it "says nothing about the project or its languages where nothing is known, and names one day once" do
    repo.update!(description: nil)
    record = described_class.new(user, row.with(since: now - 2.hours), now: now)

    expect(record.text).to eq(<<~TEXT)
      Project: shipnote
      Started: 1 Mar 2024. The period ends on its day 1005. 4 public commits.
      Period: Mon 30 Nov 2026

      Commits that reached the default branch in the period, oldest first:
    TEXT
    expect(record.commits_count).to eq(0)
  end

  it "reads the builder's own words about the project first" do
    repo.update!(description_edit: "Release notes people read.")

    expect(described_class.new(user, row, now: now).text).to include("About: Release notes people read.\n")
  end

  it "reads a commit written before the period that reached the default branch in it, at the day it was written" do
    commit("Drafts: ask for one from the entry box", "2026-11-10 09:00 UTC", landed_at: Time.zone.parse("2026-11-29 23:00 UTC"))

    expect(described_class.new(user, row, now: now).text).to include("1. Tue 10 Nov, 04:00. Drafts: ask for one from the entry box\n")
  end

  it "reads the newest 60 of a longer period, and counts them all" do
    62.times { |index| commit("Sync #{index}", "2026-11-26 00:00 UTC", occurred_at: Time.zone.parse("2026-11-26 00:00 UTC") + index.minutes) }
    record = described_class.new(user, row, now: now)

    expect(record.commits_count).to eq(65)
    expect(record.text).to include("The last 60 of the 65 commits that reached the default branch in the period, oldest first:\n1. Wed 25 Nov, 19:04. Sync 4\n")
    expect(record.text).to include("60. Sun 29 Nov, 17:10. Email digest: a weekly option\n")
  end

  it "reads the five languages with the most lines" do
    commit("Polyglot", "2026-11-28 12:00 UTC", **stats(70, 0, 6, { "Go" => 1, "Rust" => 2, "CSS" => 70, "HTML" => 50, "Shell" => 3 }))

    expect(described_class.new(user, row, now: now).text).to end_with("Languages, most lines first: CSS, Ruby, HTML, JavaScript, Shell\n")
  end
end
