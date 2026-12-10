require "rails_helper"

RSpec.describe FxTwitterGateway do
  let(:url) { "https://api.fxtwitter.com/2/profile/nora_ships/statuses" }
  let(:json) { { "Content-Type" => "application/json" } }

  def status(id, text, at:, author: "nora_ships", reposted_by: nil)
    { id: id, url: "https://x.com/#{author}/status/#{id}", text: text, created_timestamp: at.to_i, author: { screen_name: author },
      reposted_by: reposted_by, replying_to: nil }
  end

  describe ".posts" do
    it "reads the handle's latest posts, a repost marked as one" do
      at = Time.zone.parse("2026-12-10 14:03:07")
      stub_request(:get, url).with(headers: { "User-Agent" => "openstage/1" })
        .to_return(status: 200, headers: json, body: { code: 200, results: [ status("2", "Shipnote got a digest.", at: at),
                                                                              status("1", "Nice one", at: at, author: "kim", reposted_by: { screen_name: "nora_ships" }) ] }.to_json)

      expect(described_class.posts("nora_ships")).to eq([
        FxTwitterGateway::Post.new(id: "2", url: "https://x.com/nora_ships/status/2", text: "Shipnote got a digest.", posted_at: at, author: "nora_ships", repost: false),
        FxTwitterGateway::Post.new(id: "1", url: "https://x.com/kim/status/1", text: "Nice one", posted_at: at, author: "kim", repost: true)
      ])
    end

    it "reads an answer with no posts as none, as FxTwitter gives at times" do
      stub_request(:get, url).to_return(status: 200, headers: json, body: { code: 200, results: [] }.to_json)

      expect(described_class.posts("nora_ships")).to eq([])
    end

    it "raises when FxTwitter does not answer" do
      stub_request(:get, url).to_return(status: 502)

      expect { described_class.posts("nora_ships") }.to raise_error(ApplicationGateway::ServerError)
    end
  end
end
