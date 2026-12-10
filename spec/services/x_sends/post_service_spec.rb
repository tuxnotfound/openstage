require "rails_helper"

RSpec.describe XSends::PostService do
  let(:user) { create(:user) }
  let(:x_send) { create(:x_send, user: user) }
  let(:fields) do
    { "entry_type" => "shipped", "title" => "Shipped dark mode", "body" => "Every page follows the system.", "url" => "https://shipnote.app",
      "repo_name" => "nora/shipnote", "occurred_at" => "2026-12-10T14:02" }
  end

  def service(**overrides)
    described_class.new(user: user, x_send: x_send, fields: fields, **overrides)
  end

  it "puts the entry on the stage as typed, logged by hand, and closes the send, with the post's address when found on X" do
    posting = service(post_url: "https://x.com/nora/status/42")

    expect(posting.call).to be(true)
    expect(posting.entry).to have_attributes(user: user, source: "manual", entry_type: "shipped", title: "Shipped dark mode",
                                             body: "Every page follows the system.", url: "https://shipnote.app", repo_name: "nora/shipnote",
                                             occurred_at: Time.zone.parse("2026-12-10 14:02"))
    expect(x_send.reload).to have_attributes(entry: posting.entry, post_url: "https://x.com/nora/status/42")
  end

  it "refuses what the entry refuses, and leaves the send open" do
    posting = service(fields: fields.merge("title" => " ", "url" => "shipnote.app"))

    expect { expect(posting.call).to be(false) }.not_to change(Entry, :count)
    expect(posting.errors.full_messages).to contain_exactly("Title can't be blank", "Url must start with http:// or https://")
    expect(x_send.reload.entry).to be_nil
  end

  it "refuses a send closed since it was read, as when Post entry and a find on X come at once" do
    posting = service
    XSend.where(id: x_send.id).update_all(entry_id: create(:entry, user: user, source: "manual").id)

    expect(posting.call).to be(false)
    expect(posting.errors.full_messages).to eq([ "This entry is already posted." ])
    expect(Entry.count).to eq(1)
  end

  it "refuses another builder's send, and a draft's" do
    expect(service(x_send: create(:x_send)).tap(&:call).errors.full_messages).to eq([ "No such entry." ])

    drafted = create(:x_send, user: user, post_draft: create(:post_draft, user: user))
    expect(service(x_send: drafted).tap(&:call).errors.full_messages).to eq([ "No such entry." ])
    expect(Entry.count).to eq(0)
  end
end
