require "rails_helper"

RSpec.describe XSends::FindService do
  let(:user) { create(:user, x_username: "Nora_Ships", x_user_id: "77") }
  let(:repo) { create(:github_repo, user: user, full_name: "nora/shipnote") }
  let(:sent_at) { Time.zone.parse("2026-12-10 14:02:30") }
  let(:post) { "Shipnote got a weekly digest. It goes out on Mondays, in each reader's own time zone." }
  let(:draft) { create(:post_draft, user: user, github_repo: repo) }
  let(:x_send) do
    create(:x_send, user: user, post_draft: draft, sent_at: sent_at,
                    fields: { "entry_type" => "shipped", "post" => post, "url" => "", "repo_name" => "nora/shipnote", "occurred_at" => "2026-12-10T14:02" })
  end
  let(:typed) do
    create(:x_send, user: user, sent_at: sent_at,
                    fields: { "entry_type" => "milestone", "title" => "Shipped dark mode", "body" => "", "url" => "", "repo_name" => "nora/shipnote",
                              "occurred_at" => "2026-12-10T14:02" })
  end

  around { |example| travel_to(sent_at + 3.minutes) { example.run } }

  def on_x(*posts)
    allow(FxTwitterGateway).to receive(:posts).with("Nora_Ships").and_return(posts)
  end

  def x_post(text, id: "9", at: sent_at + 1.minute, author: "nora_ships", repost: false)
    FxTwitterGateway::Post.new(id: id, url: "https://x.com/#{author}/status/#{id}", text: text, posted_at: at, author: author, repost: repost)
  end

  it "puts a draft's entry on the stage from the box as sent, linked to the post, once the post is on X" do
    on_x(x_post("gm"), x_post("#{post} https://shipnote.app", id: "42"))
    finding = described_class.new(x_send: x_send)

    expect(finding.call).to be(true)
    expect(finding.found).to be(true)
    expect(draft.reload).to have_attributes(shared_on_x: true)
    expect(x_send.reload).to have_attributes(entry: draft.entry, post_url: "https://x.com/nora_ships/status/42")
    expect(draft.entry).to have_attributes(source: "manual", entry_type: "shipped", title: "Shipnote got a weekly digest.",
                                           url: "https://x.com/nora_ships/status/42", repo_name: "nora/shipnote",
                                           occurred_at: Time.zone.parse("2026-12-10 14:02"))
  end

  it "puts an entry typed in the box on the stage the same way, its one line found in the post" do
    on_x(x_post("Shipped dark mode for Shipnote today", id: "43"))
    finding = described_class.new(x_send: typed)

    expect(finding.call).to be(true)
    expect(finding.found).to be(true)
    expect(typed.reload.post_url).to eq("https://x.com/nora_ships/status/43")
    expect(typed.entry).to have_attributes(user: user, source: "manual", entry_type: "milestone", title: "Shipped dark mode",
                                           url: "https://x.com/nora_ships/status/43", repo_name: "nora/shipnote")
  end

  it "keeps a link the builder gave as the entry's" do
    x_send.update!(fields: x_send.fields.merge("url" => "https://shipnote.app"))
    on_x(x_post(post))
    described_class.new(x_send: x_send).call

    expect(draft.reload.entry.url).to eq("https://shipnote.app")
    expect(x_send.reload.post_url).to eq("https://x.com/nora_ships/status/9")
  end

  it "does not take a post from before Post to X, a repost, or another post" do
    on_x(x_post(post, at: sent_at - 10.minutes), x_post(post, author: "kim", repost: true), x_post("Back on invoices for Tallybook today."))
    finding = described_class.new(x_send: x_send)

    expect(finding.call).to be(true)
    expect(finding.found).to be(false)
    expect(draft.reload.entry).to be_nil
  end

  it "looks no more once the entry is on the stage, or its time on X is over" do
    allow(FxTwitterGateway).to receive(:posts)

    typed.update!(entry: create(:entry, user: user, source: "manual"))
    described_class.new(x_send: typed).call
    x_send.update!(sent_at: 16.minutes.ago)
    described_class.new(x_send: x_send).call

    expect(FxTwitterGateway).not_to have_received(:posts)
  end

  it "does not look while the builder's X account is not read, as an X username typed by hand may not be the one that posts" do
    allow(FxTwitterGateway).to receive(:posts)
    user.update!(x_user_id: nil)
    finding = described_class.new(x_send: x_send)

    expect(finding.call).to be(true)
    expect(finding.found).to be_nil
    expect(FxTwitterGateway).not_to have_received(:posts)
  end
end
