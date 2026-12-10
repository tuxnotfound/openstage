require "rails_helper"

RSpec.describe PostDrafts::PostService do
  let(:user) { create(:user) }
  let(:repo) { create(:github_repo, user: user, full_name: "nora/shipnote") }
  let(:draft) { create(:post_draft, user: user, github_repo: repo) }
  let(:post) { "In shipnote you can now schedule a note. Readers get a digest on Mondays! Is it on? Yes." }

  def service(**overrides)
    described_class.new(user: user, draft: draft, post: post, entry_type: "shipped", url: "", repo_name: "nora/shipnote",
                        occurred_at: "2026-11-30T17:02", to_x: nil, **overrides)
  end

  it "makes an entry logged by hand: the first sentence its line, the rest its detail" do
    posting = service

    expect(posting.call).to be(true)
    expect(posting.entry).to have_attributes(user: user, source: "manual", entry_type: "shipped", title: "In shipnote you can now schedule a note.",
                                             body: "Readers get a digest on Mondays! Is it on? Yes.", url: "", repo_name: "nora/shipnote",
                                             occurred_at: Time.zone.parse("2026-11-30 17:02"), visibility: "public_entry")
  end

  it "cuts at the first . ! or ? a space follows, so a version or a link stays whole" do
    posting = service(post: "Released v1.2.0 of shipnote.io's widget! The bell shows unread notes.", entry_type: "released")
    posting.call

    expect(posting.entry).to have_attributes(title: "Released v1.2.0 of shipnote.io's widget!", body: "The bell shows unread notes.", entry_type: "released")
  end

  it "gives a post of one sentence no detail" do
    posting = service(post: "  Readers can now get a weekly digest.  \n")
    posting.call

    expect(posting.entry).to have_attributes(title: "Readers can now get a weekly digest.", body: nil)
  end

  it "keeps a line with no end mark whole" do
    posting = service(post: "Weekly digests are in")
    posting.call

    expect(posting.entry.title).to eq("Weekly digests are in")
  end

  it "takes the link, and a kind only from the box's five" do
    posting = service(url: "https://x.com/nora/status/1", entry_type: "posted")
    posting.call

    expect(posting.entry).to have_attributes(url: "https://x.com/nora/status/1", entry_type: "shipped")
  end

  it "ties the draft to its entry, and marks whether it went on to X" do
    service.call
    expect(draft.reload).to have_attributes(entry: Entry.last, shared_on_x: false)

    other = create(:post_draft, user: user, github_repo: repo)
    service(draft: other, to_x: "1").call
    expect(other.reload).to have_attributes(entry: Entry.last, shared_on_x: true)
  end

  it "closes what Post to X sent from the draft, with where the post is on X once found there" do
    x_send = create(:x_send, user: user, post_draft: draft)
    service(to_x: true, x_post_url: "https://x.com/nora/status/42").call

    expect(draft.reload).to have_attributes(shared_on_x: true)
    expect(x_send.reload).to have_attributes(entry: draft.entry, post_url: "https://x.com/nora/status/42")

    other = create(:post_draft, user: user, github_repo: repo)
    sent = create(:x_send, user: user, post_draft: other)
    service(draft: other).call
    expect(sent.reload).to have_attributes(entry: other.reload.entry, post_url: nil)
  end

  it "refuses a draft posted since it was read, as when Post entry and a find on X come at once" do
    posting = service
    PostDraft.where(id: draft.id).update_all(entry_id: create(:entry, user: user, source: "manual").id)

    expect(posting.call).to be(false)
    expect(posting.errors.full_messages).to eq([ "This draft is already posted." ])
    expect(Entry.manual.count).to eq(1)
  end

  it "refuses an empty post as an entry with no line is refused, and leaves the draft as it was" do
    posting = service(post: "  ")

    expect { expect(posting.call).to be(false) }.not_to change(Entry, :count)
    expect(posting.errors.full_messages).to eq([ "Title can't be blank" ])
    expect(draft.reload.entry).to be_nil
  end

  it "refuses a link the entry refuses, and leaves the draft as it was" do
    posting = service(url: "javascript:alert(1)")

    expect { expect(posting.call).to be(false) }.not_to change(Entry, :count)
    expect(posting.errors.full_messages).to eq([ "Url must start with http:// or https://" ])
    expect(draft.reload.entry).to be_nil
  end

  it "refuses another builder's draft" do
    posting = service(draft: create(:post_draft))

    expect { expect(posting.call).to be(false) }.not_to change(Entry, :count)
    expect(posting.errors.full_messages).to eq([ "No such draft." ])
  end

  it "refuses a draft already posted" do
    service.call
    posting = service

    expect { expect(posting.call).to be(false) }.not_to change(Entry, :count)
    expect(posting.errors.full_messages).to eq([ "This draft is already posted." ])
  end

  it "leaves the draft, unposted, when its entry is deleted" do
    service.call
    Entry.last.destroy!

    expect(draft.reload).to have_attributes(entry_id: nil, posted?: false)
  end
end
