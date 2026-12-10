require "rails_helper"

RSpec.describe XSend do
  let(:x_send) { build(:x_send) }

  it "waits for 15 minutes from Post to X, then misses, and neither once its entry is on the stage" do
    x_send.sent_at = 14.minutes.ago
    expect([ x_send.waiting?, x_send.missed? ]).to eq([ true, false ])

    x_send.sent_at = 16.minutes.ago
    expect([ x_send.waiting?, x_send.missed? ]).to eq([ false, true ])

    x_send.entry = create(:entry, user: x_send.user, source: "manual")
    expect([ x_send.waiting?, x_send.missed? ]).to eq([ false, false ])
  end

  it "sent to X a draft's post, or a typed entry's line, detail and link" do
    x_send.fields = { "title" => "Shipped dark mode", "body" => "", "url" => "https://shipnote.app" }
    expect(x_send.text).to eq("Shipped dark mode\n\nhttps://shipnote.app")

    draft = create(:post_draft)
    drafted = build(:x_send, user: draft.user, post_draft: draft, fields: { "post" => "Shipnote got a digest.", "title" => "ignored" })
    expect(drafted.text).to eq("Shipnote got a digest.")
  end

  it "lists the builder's open sends typed in the box, apart from a draft's and one on the stage" do
    user = create(:user)
    typed = create(:x_send, user: user)
    create(:x_send, user: user, post_draft: create(:post_draft, user: user))
    create(:x_send, user: user, entry: create(:entry, user: user, source: "manual"))

    expect(user.x_sends.typed.open).to eq([ typed ])
  end

  it "goes with its draft, its entry, and its builder" do
    draft = create(:post_draft)
    create(:x_send, user: draft.user, post_draft: draft)
    entry = create(:entry, source: "manual")
    create(:x_send, user: entry.user, entry: entry)

    expect { draft.destroy! }.to change(described_class, :count).by(-1)
    expect { entry.destroy! }.to change(described_class, :count).by(-1)
  end
end
