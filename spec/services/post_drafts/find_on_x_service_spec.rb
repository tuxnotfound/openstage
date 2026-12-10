require "rails_helper"

RSpec.describe PostDrafts::FindOnXService do
  let(:user) { create(:user, x_username: "Nora_Ships") }
  let(:repo) { create(:github_repo, user: user, full_name: "nora/shipnote") }
  let(:sent_at) { Time.zone.parse("2026-12-10 14:02:30") }
  let(:post) { "Shipnote got a weekly digest. It goes out on Mondays, in each reader's own time zone." }
  let(:draft) do
    create(:post_draft, user: user, github_repo: repo, x_sent_at: sent_at,
                        x_sent: { "post" => post, "kind" => "shipped", "link" => "", "project" => "nora/shipnote", "occurred_at" => "2026-12-10T14:02" })
  end

  around { |example| travel_to(sent_at + 3.minutes) { example.run } }

  def on_x(*posts)
    allow(FxTwitterGateway).to receive(:posts).with("Nora_Ships").and_return(posts)
  end

  def x_post(text, id: "9", at: sent_at + 1.minute, author: "nora_ships", repost: false)
    FxTwitterGateway::Post.new(id: id, url: "https://x.com/#{author}/status/#{id}", text: text, posted_at: at, author: author, repost: repost)
  end

  it "puts the entry on the stage from the box as sent, linked to the post, once the post is on X" do
    on_x(x_post("gm"), x_post("#{post} https://shipnote.app", id: "42"))
    finding = described_class.new(draft: draft)

    expect(finding.call).to be(true)
    expect(finding.found).to be(true)
    expect(draft.reload).to have_attributes(shared_on_x: true, x_post_url: "https://x.com/nora_ships/status/42")
    expect(draft.entry).to have_attributes(source: "manual", entry_type: "shipped", title: "Shipnote got a weekly digest.",
                                           url: "https://x.com/nora_ships/status/42", repo_name: "nora/shipnote",
                                           occurred_at: Time.zone.parse("2026-12-10 14:02"))
  end

  it "keeps a link the builder gave as the entry's" do
    draft.update!(x_sent: draft.x_sent.merge("link" => "https://shipnote.app"))
    on_x(x_post(post))
    described_class.new(draft: draft).call

    expect(draft.reload.entry.url).to eq("https://shipnote.app")
    expect(draft.x_post_url).to eq("https://x.com/nora_ships/status/9")
  end

  it "does not take a post from before Post to X, a repost, or another post" do
    on_x(x_post(post, at: sent_at - 10.minutes), x_post(post, author: "kim", repost: true), x_post("Back on invoices for Tallybook today."))
    finding = described_class.new(draft: draft)

    expect(finding.call).to be(true)
    expect(finding.found).to be(false)
    expect(draft.reload.entry).to be_nil
  end

  it "looks no more once the draft is posted, or its time on X is over" do
    allow(FxTwitterGateway).to receive(:posts)

    draft.update!(entry: create(:entry, user: user, source: "manual"))
    described_class.new(draft: draft).call
    draft.update!(entry: nil, x_sent_at: 16.minutes.ago)
    described_class.new(draft: draft).call

    expect(FxTwitterGateway).not_to have_received(:posts)
  end
end
