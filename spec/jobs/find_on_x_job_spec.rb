require "rails_helper"

RSpec.describe FindOnXJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user, x_username: "nora_ships", x_user_id: "77") }
  let(:x_send) { create(:x_send, user: user, sent_at: 1.minute.ago) }
  let(:sent_at) { x_send.sent_at.iso8601(6) }

  def on_x(text)
    allow(FxTwitterGateway).to receive(:posts)
      .and_return([ FxTwitterGateway::Post.new(id: "9", url: "https://x.com/nora_ships/status/9", text: text, posted_at: Time.current, author: "nora_ships", repost: false) ])
  end

  it "posts the entry when the post is on X, and looks no more" do
    on_x("Shipped dark mode for Shipnote")
    freeze_time { described_class.perform_now(x_send.id, sent_at) }

    expect(x_send.reload.entry).to have_attributes(title: "Shipped dark mode")
    expect(described_class).not_to have_been_enqueued
  end

  it "looks again in half a minute while the post is not there, or FxTwitter does not answer" do
    on_x("Back on invoices for Tallybook today.")
    freeze_time do
      described_class.perform_now(x_send.id, sent_at)
      expect(described_class).to have_been_enqueued.with(x_send.id, sent_at).at(30.seconds.from_now)
    end

    clear_enqueued_jobs
    allow(FxTwitterGateway).to receive(:posts).and_raise(ApplicationGateway::ServerError.new(status: 502))
    described_class.perform_now(x_send.id, sent_at)
    expect(described_class).to have_been_enqueued.with(x_send.id, sent_at)
  end

  it "stops once its time is over, the entry is on the stage, or sending again started its own turns" do
    allow(FxTwitterGateway).to receive(:posts)
    sent_at

    travel_to(16.minutes.from_now) { described_class.perform_now(x_send.id, sent_at) }
    described_class.perform_now(x_send.id, 1.hour.ago.iso8601(6))
    x_send.update!(entry: create(:entry, user: user, source: "manual"))
    described_class.perform_now(x_send.id, sent_at)

    expect(FxTwitterGateway).not_to have_received(:posts)
    expect(described_class).not_to have_been_enqueued
  end
end
