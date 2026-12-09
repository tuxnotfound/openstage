require "rails_helper"

RSpec.describe PostDrafts::Offer do
  let(:user) { create(:user, time_zone: "Europe/Lisbon") }
  let(:now) { Time.zone.parse("2026-11-30 17:00 UTC") }
  let!(:shipnote) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote") }
  let!(:quietmail) { create(:github_repo, user: user, name: "quietmail", full_name: "nora/quietmail") }

  def commits(repo, count, at: now - 1.day, **attributes)
    create_list(:entry, count, user: user, repo_name: repo.full_name, occurred_at: at, source: "github", entry_type: "shipped", **attributes)
  end

  def logged(repo, at:, entry_type: "note")
    create(:entry, user: user, repo_name: repo.full_name, source: "manual", entry_type: entry_type, occurred_at: at)
  end

  def offer
    described_class.new(user, now: now)
  end

  it "offers a project from three commits a stranger sees in the last seven days, with that count" do
    commits(shipnote, 3)
    commits(quietmail, 2)
    commits(quietmail, 5, at: now - 8.days)

    expect(offer.rows.map { |row| [ row.repo, row.commits ] }).to eq([ [ shipnote, 3 ] ])
    expect(offer).to be_any
  end

  it "counts a commit from when it reached the page, so work written weeks ago and merged today is offered" do
    commits(shipnote, 3, at: now - 20.days, landed_at: now - 1.hour)

    expect(offer.rows.map { |row| [ row.repo, row.commits ] }).to eq([ [ shipnote, 3 ] ])
  end

  it "keeps the whole week after an entry logged by hand: a posted feature is marked, not dropped" do
    commits(shipnote, 4, at: now - 3.days)
    logged(shipnote, at: now - 2.days, entry_type: "shipped")
    commits(shipnote, 2, at: now - 1.day)

    expect(offer.rows.sole).to have_attributes(repo: shipnote, commits: 6)
  end

  it "reads past a merge whatever its title, the page keeping it" do
    commits(shipnote, 2)
    commits(shipnote, 1, title: "Merge main into drafted-posts")

    expect(offer.rows).to be_empty
  end

  it "gives a project's newest 60 commits of the week, the last to reach its page first, for its features" do
    commits(shipnote, 1, at: now - 9.days, title: "Old")
    commits(shipnote, 1, at: now - 20.days, landed_at: now - 1.hour, title: "Merged today")
    commits(shipnote, 60, at: now - 2.days, title: "Sync")
    commits(quietmail, 3, title: "Elsewhere")

    expect(offer.commits_for(shipnote).map(&:title)).to eq([ "Merged today", *[ "Sync" ] * 59 ])
  end

  it "leaves out a project off the stage, private entries, hidden ones, tooling noise and other builders' commits" do
    off = create(:github_repo, user: user, name: "off", full_name: "nora/off", included: false)
    commits(off, 5)
    commits(shipnote, 2)
    commits(shipnote, 3, visibility: "private")
    commits(shipnote, 3, hidden: true)
    [ "Merge pull request #4 from nora/x", "chore(deps): bump rack", "Bump rails from 8.1.3 to 8.1.4" ].each { |title| commits(shipnote, 1, title: title) }
    create_list(:entry, 3, user: create(:user), repo_name: shipnote.full_name, occurred_at: now - 1.day)

    expect(offer.rows).to be_empty
  end

  it "leaves out a project whose builder hides its commits from visitors" do
    shipnote.update!(hidden_numbers: [ "commits" ])
    commits(shipnote, 3)

    expect(offer.rows).to be_empty
  end

  it "puts the busiest first, then goes by name" do
    hexgrid = create(:github_repo, user: user, name: "hexgrid", full_name: "nora/hexgrid")
    commits(shipnote, 3)
    commits(quietmail, 8)
    commits(hexgrid, 3)

    expect(offer.rows.map { |row| row.repo.name }).to eq(%w[quietmail hexgrid shipnote])
  end

  it "reads in the same few queries however many projects are busy" do
    reads = lambda do
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { offer.rows }
      count
    end
    commits(shipnote, 3)
    few = reads.call

    5.times { |index| commits(create(:github_repo, user: user, full_name: "nora/busy#{index}"), 4) }
    create(:github_repo, user: user, full_name: "nora/logged").then { |repo| logged(repo, at: now - 3.days) && commits(repo, 3) }

    expect(reads.call).to eq(few).and be <= 2
  end

  describe "#drafts_left" do
    let(:user) { create(:user, time_zone: "Asia/Tokyo") }

    def drafted(at, status: "drafted")
      create(:post_draft, user: user, github_repo: shipnote, status: status, created_at: at)
    end

    it "is three a day on Free, the day in the builder's zone, less the drafts and declines asked for" do
      # Now is 02:00 on 12-01 in Tokyo.
      drafted(now - 3.hours)                       # 23:00 on 11-30 in Tokyo: the day before
      drafted(now - 1.hour, status: "declined")    # 01:00 on 12-01: counted
      drafted(now - 30.minutes, status: "failed")  # did not arrive: not counted

      expect(offer.drafts_left).to eq(2)
    end

    it "is ten a day on Pro" do
      user.update!(pro: true)
      3.times { drafted(now - 10.minutes) }

      expect(offer.drafts_left).to eq(7)
    end

    it "never goes under none" do
      4.times { drafted(now - 10.minutes) }

      expect(offer.drafts_left).to eq(0)
    end

    it "has no end for the owner" do
      user.update!(github_username: "tuxnotfound")
      12.times { drafted(now - 10.minutes) }

      expect(offer.drafts_left).to be_positive
    end
  end
end
