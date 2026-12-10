require "rails_helper"
require "support/env_helper"

RSpec.describe XSends::SendService do
  include ActiveJob::TestHelper

  let(:user) { create(:user, x_username: "nora_ships", x_user_id: "77") }
  let(:repo) { create(:github_repo, user: user, full_name: "nora/shipnote") }
  let(:draft) { create(:post_draft, user: user, github_repo: repo) }
  let(:draft_fields) do
    { "entry_type" => "shipped", "post" => "Shipnote got a digest. It goes out on Mondays.", "url" => "", "repo_name" => "nora/shipnote",
      "occurred_at" => "2026-12-10T14:02" }
  end
  let(:typed_fields) do
    { "entry_type" => "milestone", "title" => "Shipped dark mode", "body" => "Every page follows the system.", "url" => "https://shipnote.app",
      "repo_name" => "", "occurred_at" => "2026-12-10T14:02" }
  end

  def service(**overrides)
    described_class.new(user: user, draft: draft, fields: draft_fields, **overrides)
  end

  def typed(**overrides)
    described_class.new(user: user, fields: typed_fields, **overrides)
  end

  it "keeps a draft's box as it stood and when, posts no entry, and starts looking for the post on X" do
    freeze_time do
      expect { expect(service.call).to be(true) }.not_to change(Entry, :count)

      expect(draft.reload.x_send).to have_attributes(user: user, sent_at: Time.current, entry: nil, post_url: nil, fields: draft_fields)
      expect(FindOnXJob).to have_been_enqueued.with(draft.x_send.id, Time.current.iso8601(6)).at(30.seconds.from_now)
    end
  end

  it "keeps an entry typed in the box the same way, with no draft" do
    freeze_time do
      sending = typed
      expect { expect(sending.call).to be(true) }.not_to change(Entry, :count)

      expect(sending.x_send.reload).to have_attributes(user: user, post_draft: nil, sent_at: Time.current, entry: nil, fields: typed_fields)
      expect(sending.x_send.text).to eq("Shipped dark mode\n\nEvery page follows the system.\n\nhttps://shipnote.app")
      expect(FindOnXJob).to have_been_enqueued.with(sending.x_send.id, Time.current.iso8601(6))
    end
  end

  it "starts over when the same draft, or the box holding a send, is sent again" do
    service.call
    travel 20.minutes
    expect { service(fields: draft_fields.merge("post" => "Shipnote got a weekly digest. Mondays.")).call }.not_to change(XSend, :count)
    expect(draft.reload.x_send).to have_attributes(sent_at: be_within(1.second).of(Time.current), fields: include("post" => "Shipnote got a weekly digest. Mondays."))

    held = typed.tap(&:call).x_send
    expect { typed(x_send: held, fields: typed_fields.merge("title" => "Dark mode is live")).call }.not_to change(XSend, :count)
    expect(held.reload.fields["title"]).to eq("Dark mode is live")
  end

  it "sends for a builder whose X account is not read yet while X's page can read it, and refuses while it cannot" do
    user.update!(x_user_id: nil)

    with_env("X_CLIENT_ID" => "", "X_CLIENT_SECRET" => "") do
      expect(typed.tap(&:call).errors.full_messages).to eq([ "Post to X isn't set up yet." ])
      expect(XSend.count).to eq(0)
    end
    with_env("X_CLIENT_ID" => "client", "X_CLIENT_SECRET" => "secret") do
      expect(typed.call).to be(true)
    end
  end

  it "refuses what Post entry refuses: an empty post or line, a bad link, a draft posted, another builder's" do
    expect(service(fields: draft_fields.merge("post" => " ")).tap(&:call).errors.full_messages).to eq([ "Title can't be blank" ])
    expect(typed(fields: typed_fields.merge("title" => "")).tap(&:call).errors.full_messages).to eq([ "Title can't be blank" ])
    expect(typed(fields: typed_fields.merge("url" => "shipnote.app")).tap(&:call).errors.full_messages)
      .to eq([ "Url must start with http:// or https://" ])

    draft.update!(entry: create(:entry, user: user, source: "manual"))
    expect(service.tap(&:call).errors.full_messages).to eq([ "This draft is already posted." ])

    other = create(:post_draft)
    expect(service(draft: other).tap(&:call).errors.full_messages).to eq([ "No such draft." ])
    expect(XSend.count).to eq(0)
    expect(FindOnXJob).not_to have_been_enqueued
  end
end
