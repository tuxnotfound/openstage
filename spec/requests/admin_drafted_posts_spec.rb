require "rails_helper"

# /admin's panel of drafted posts (DRAFTED_POSTS_BUILD.md, Stage 2).
RSpec.describe "Admin, drafted posts", type: :request do
  let(:owner) { create(:user, github_username: "tuxnotfound", username: "tuxnotfound") }
  let(:nora) { create(:user) }
  let(:sam) { create(:user) }

  def draft(user, name, status: "drafted", tokens: [ 9_943, 307 ], posted: nil, at: 1.day.ago, text: "A post.")
    repo = user.github_repos.find_by(name: name) || create(:github_repo, user: user, name: name, full_name: "#{user.username}/#{name}")
    entry = create(:entry, user: user, source: "manual", entry_type: "shipped") if posted
    create(:post_draft, user: user, github_repo: repo, status: status, text: text, input_tokens: tokens&.first, output_tokens: tokens&.last,
                        entry: entry, shared_on_x: posted == :to_x, created_at: at)
  end

  before do
    draft(nora, "shipnote", posted: :to_x)
    draft(nora, "quietmail", status: "declined", tokens: [ 9_950, 250 ], text: "The titles only say 'sync'.", at: 2.days.ago)
    draft(nora, "tidepool", status: "failed", tokens: nil, text: nil)
    draft(sam, "hexgrid", tokens: [ 10_000, 400 ])
    draft(sam, "hexgrid", tokens: [ 9_000, 300 ], posted: :stage)
    draft(sam, "hexgrid", tokens: [ 50_000, 900 ], at: 40.days.ago)
    draft(create(:user, internal: true), "test", tokens: [ 50_000, 900 ])
    draft(owner, "openstage", tokens: [ 10_000, 500 ], posted: :to_x)
    sign_in_as(owner)
  end

  it "counts the window's drafts of builders other than me, what came of them and what they cost" do
    get "/admin"
    panel = Nokogiri::HTML(response.body).at_css("section[aria-labelledby='drafted-posts']")

    expect(panel.at_css("h2").text).to eq("Drafted posts, builders other than you")
    expect(panel.css("[data-drafts-step]").map { |row| [ row["data-drafts-step"], row["data-count"] ] }).to eq([
      [ "builders", "2" ], [ "capped", "0" ], [ "capped_days", "0" ], [ "drafted", "3" ], [ "declined", "1" ], [ "failed", "1" ], [ "posted", "2" ], [ "posted_to_x", "1" ],
      [ "tokens_in", "38,893" ], [ "tokens_out", "1,257" ], [ "price", "$0.18" ]
    ])
  end

  it "counts the builders who used up a day's drafts, by their plan, in their own day" do
    kai = create(:user, time_zone: "Asia/Tokyo")
    day = 4.days.ago.in_time_zone("Asia/Tokyo").beginning_of_day
    # One Tokyo day across two UTC dates, a decline counted and a failure not; then a second day.
    [ 1, 2 ].each { |hour| draft(kai, "kite", at: day + hour.hours) }
    draft(kai, "kite", status: "declined", at: day + 23.hours)
    draft(kai, "kite", status: "failed", tokens: nil, text: nil, at: day + 23.hours)
    3.times { draft(kai, "kite", at: day + 1.day + 1.hour) }
    # Three on Pro is not Pro's day.
    3.times { draft(create(:user, pro: true), "loom", at: day + 1.hour) }

    get "/admin"
    rows = Nokogiri::HTML(response.body).css("[data-drafts-step='capped'], [data-drafts-step='capped_days']")

    expect(rows.map { |row| [ row.text.squish, row["data-count"] ] })
      .to eq([ [ "Builders who used up a day's drafts 1", "1" ], [ "Of those, the days 2", "2" ] ])
  end

  it "lists each decline with the model's own sentence, which the builder never sees" do
    get "/admin"
    declines = Nokogiri::HTML(response.body).css("section[aria-labelledby='drafted-posts'] [data-decline]")

    expect(declines.map { |row| row.text.squish }).to eq([ "#{nora.username}/quietmail #{2.days.ago.to_date.iso8601} The titles only say 'sync'." ])
  end

  it "gives my own account a line of its own, and names the price and when it was read" do
    get "/admin"
    panel = Nokogiri::HTML(response.body).at_css("section[aria-labelledby='drafted-posts']")

    expect(panel.at_css("[data-drafts-own]").text.squish)
      .to eq("Your own account: 1 draft, 0 declined, 0 did not arrive, 1 posted, 1 with Post to X; 10,000 tokens in, 500 out, $0.05.")
    expect(panel.text.squish).to include("Priced at $4 in and $20 out a million tokens, Claude Opus 5.5's list price read 2026-11-27.")
  end

  it "reads the window the page is set to" do
    get "/admin", params: { days: 60 }

    expect(response.body).to include('data-drafts-step="drafted" data-count="4"', 'data-drafts-step="tokens_in" data-count="88,893"')
  end
end
