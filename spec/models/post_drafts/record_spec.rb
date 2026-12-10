require "rails_helper"

RSpec.describe PostDrafts::Record do
  let(:user) { create(:user, time_zone: "America/New_York") }
  let(:now) { Time.zone.parse("2026-11-30 17:00 UTC") }
  let(:repo) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote", description: "Changelogs your users read.") }

  def commit(title, at, **attributes)
    create(:entry, user: user, repo_name: repo.full_name, source: "github", entry_type: "shipped", title: title, occurred_at: Time.zone.parse(at), **attributes)
  end

  def stats(additions, deletions, files, languages)
    { additions: additions, deletions: deletions, files_changed: files, languages: languages, stats_fetched_at: Time.current }
  end

  let!(:widget) { commit("Widget: show the unread count", "2026-11-25 14:05 UTC", **stats(86, 12, 3, { "Ruby" => 60, "JavaScript" => 38 })) }
  let!(:fix) { commit("fix: widget reads the wrong project", "2026-11-27 09:30 UTC", **stats(4, 1, 1, { "Ruby" => 5 })) }
  let!(:digest) { commit("Email digest: a weekly option", "2026-11-29 22:10 UTC") }

  before do
    commit("Initial commit", "2024-03-01 10:00 UTC")
    commit("A private note to self", "2026-11-28 10:00 UTC", visibility: "private")
    commit("Merge branch 'main' into digest", "2026-11-28 11:00 UTC")
  end

  def record(features)
    described_class.new(user, repo, features, now: now)
  end

  it "is the test's record() with the features picked, oldest first, each commit under its own, from what a stranger sees, in the builder's zone" do
    picked = record([ [ "Weekly email digest", [ digest ] ], [ "Unread count widget", [ fix, widget ] ] ])

    expect(picked.text).to eq(<<~TEXT)
      Project: shipnote
      About: Changelogs your users read.
      Started: 1 Mar 2024. The period ends on its day 1005. 4 public commits.
      Period: Wed 25 Nov to Mon 30 Nov 2026

      Feature 1 of 2: Unread count widget. Its commits, oldest first:
      1. Wed 25 Nov, 09:05. Widget: show the unread count (+86 -12 lines, 3 files)
      2. Fri 27 Nov, 04:30. fix: widget reads the wrong project (+4 -1 lines, 1 file)

      Feature 2 of 2: Weekly email digest. Its commits, oldest first:
      3. Sun 29 Nov, 17:10. Email digest: a weekly option

      Languages, most lines first: Ruby, JavaScript
    TEXT
    expect([ picked.commits, picked.commits_count, picked.period_start, picked.period_end ]).to eq([ [ widget, fix, digest ], 3, widget.landed_at, now ])
  end

  it "says Feature alone for one, nothing about the project or its languages where nothing is known, and names one day once" do
    repo.update!(description: nil)
    digest.update!(landed_at: now - 1.hour)

    expect(record([ [ "Weekly email digest", [ digest ] ] ]).text).to eq(<<~TEXT)
      Project: shipnote
      Started: 1 Mar 2024. The period ends on its day 1005. 4 public commits.
      Period: Mon 30 Nov 2026

      Feature: Weekly email digest. Its commits, oldest first:
      1. Sun 29 Nov, 17:10. Email digest: a weekly option
    TEXT
  end

  it "ends with the drafts already written for the features, oldest first, when the builder asks again" do
    repo.update!(description: nil)
    digest.update!(landed_at: now - 1.hour)
    again = described_class.new(user, repo, [ [ "Weekly email digest", [ digest ] ] ], drafts: [ "Readers can now get a weekly digest.", "A digest nobody opens.\n\nSo it goes out on Mondays." ], now: now)

    expect(again.text).to eq(<<~TEXT)
      Project: shipnote
      Started: 1 Mar 2024. The period ends on its day 1005. 4 public commits.
      Period: Mon 30 Nov 2026

      Feature: Weekly email digest. Its commits, oldest first:
      1. Sun 29 Nov, 17:10. Email digest: a weekly option

      The builder asked for another draft. The drafts already written for these features:
      ---
      Readers can now get a weekly digest.
      ---
      A digest nobody opens.

      So it goes out on Mondays.
      ---
    TEXT
  end

  it "puts the words a commit added where people see them under it" do
    repo.update!(description: nil)
    digest.update!(landed_at: now - 1.hour, seen_words: [ "Get a weekly digest", "Sent on Mondays." ])

    expect(record([ [ "Weekly email digest", [ digest ] ] ]).text).to include(<<~TEXT)
      1. Sun 29 Nov, 17:10. Email digest: a weekly option
         Words people see: "Get a weekly digest"; "Sent on Mondays."
    TEXT
  end

  it "reads the builder's own words about the project first" do
    repo.update!(description_edit: "Release notes people read.")

    expect(record([ [ "Weekly email digest", [ digest ] ] ]).text).to include("About: Release notes people read.\n")
  end

  it "starts the period when the first commit reached the page, and dates a commit written before it on the day it was written" do
    early = commit("Drafts: ask for one from the entry box", "2026-11-10 09:00 UTC", landed_at: Time.zone.parse("2026-11-29 23:00 UTC"))
    text = record([ [ "Drafted posts", [ early ] ] ]).text

    expect(text).to include("Period: Sun 29 Nov to Mon 30 Nov 2026\n")
    expect(text).to include("1. Tue 10 Nov, 04:00. Drafts: ask for one from the entry box\n")
  end

  it "reads the five languages with the most lines, of the commits picked alone" do
    polyglot = commit("Polyglot", "2026-11-28 12:00 UTC", **stats(70, 0, 6, { "Go" => 1, "Rust" => 2, "CSS" => 70, "HTML" => 50, "Shell" => 3, "Ruby" => 4 }))

    expect(record([ [ "Styles", [ polyglot ] ] ]).text).to end_with("Languages, most lines first: CSS, HTML, Ruby, Shell, Rust\n")
  end
end
