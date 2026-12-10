require "rails_helper"

RSpec.describe PostDrafts::SendToXService do
  include ActiveJob::TestHelper

  let(:user) { create(:user, x_username: "nora_ships") }
  let(:repo) { create(:github_repo, user: user, full_name: "nora/shipnote") }
  let(:draft) { create(:post_draft, user: user, github_repo: repo) }

  def service(**overrides)
    described_class.new(user: user, draft: draft, post: "Shipnote got a digest. It goes out on Mondays.", kind: "shipped", link: "",
                        project: "nora/shipnote", occurred_at: "2026-12-10T14:02", **overrides)
  end

  it "keeps the box as it stood and when, posts no entry, and starts looking for the post on X" do
    freeze_time do
      expect { expect(service.call).to be(true) }.not_to change(Entry, :count)

      expect(draft.reload).to have_attributes(x_sent_at: Time.current, entry: nil, x_post_url: nil, x_sent: {
        "post" => "Shipnote got a digest. It goes out on Mondays.", "kind" => "shipped", "link" => "", "project" => "nora/shipnote",
        "occurred_at" => "2026-12-10T14:02"
      })
      expect(FindOnXJob).to have_been_enqueued.with(draft.id, Time.current.iso8601(6)).at(30.seconds.from_now)
    end
  end

  it "saves the X username given beside the button when Settings has none, and keeps one Settings has" do
    user.update!(x_username: nil)
    service(x_username: "@nora_ships").call
    expect(user.reload.x_username).to eq("nora_ships")

    service(x_username: "someone_else").call
    expect(user.reload.x_username).to eq("nora_ships")
  end

  it "refuses an X username X would not take, and keeps the draft as it was" do
    user.update!(x_username: nil)
    sending = service(x_username: "nora ships!")

    expect(sending.call).to be(false)
    expect(sending.errors.full_messages).to eq([ "X username takes letters, numbers and underscores, up to 15" ])
    expect(draft.reload.x_sent_at).to be_nil
    expect(FindOnXJob).not_to have_been_enqueued
  end

  it "refuses what Post entry refuses: an empty post, a draft posted, another builder's" do
    expect(service(post: " ").tap(&:call).errors.full_messages).to eq([ "Post can't be blank" ])

    draft.update!(entry: create(:entry, user: user, source: "manual"))
    expect(service.tap(&:call).errors.full_messages).to eq([ "This draft is already posted." ])

    other = create(:post_draft)
    expect(service(draft: other).tap(&:call).errors.full_messages).to eq([ "No such draft." ])
    expect(FindOnXJob).not_to have_been_enqueued
  end
end
