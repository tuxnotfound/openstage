require "rails_helper"
require "support/env_helper"

RSpec.describe XGateway do
  let(:json) { { "Content-Type" => "application/json" } }

  around { |example| with_env("X_CLIENT_ID" => "client", "X_CLIENT_SECRET" => "secret") { example.run } }

  describe ".authorize_url" do
    it "sends the builder to X's page with the app, the callback, the account read alone, the state and the verifier's SHA-256" do
      url = URI(described_class.authorize_url(redirect_uri: "https://openstage.test/x_account/callback", state: "s1", verifier: "v" * 64))

      expect("#{url.scheme}://#{url.host}#{url.path}").to eq("https://x.com/i/oauth2/authorize")
      expect(url.query).to include("scope=tweet.read%20users.read")
      expect(Rack::Utils.parse_query(url.query)).to eq(
        "response_type" => "code", "client_id" => "client", "redirect_uri" => "https://openstage.test/x_account/callback",
        "scope" => "tweet.read users.read", "state" => "s1", "code_challenge_method" => "S256",
        "code_challenge" => Base64.urlsafe_encode64(Digest::SHA256.digest("v" * 64), padding: false)
      )
    end
  end

  describe ".account" do
    it "trades the code for a token as a form, with the app's id and secret, and reads the account once" do
      stub_request(:post, "https://api.x.com/2/oauth2/token")
        .with(basic_auth: %w[client secret], headers: { "Content-Type" => "application/x-www-form-urlencoded" },
              body: { code: "c0de", grant_type: "authorization_code", redirect_uri: "https://openstage.test/x_account/callback", code_verifier: "v1" })
        .to_return(status: 200, headers: json, body: { token_type: "bearer", expires_in: 7200, access_token: "t0ken", scope: "tweet.read users.read" }.to_json)
      stub_request(:get, "https://api.x.com/2/users/me").with(headers: { "Authorization" => "Bearer t0ken" })
        .to_return(status: 200, headers: json, body: { data: { id: "2244994945", name: "Nora", username: "Nora_Ships" } }.to_json)

      expect(described_class.account(code: "c0de", verifier: "v1", redirect_uri: "https://openstage.test/x_account/callback"))
        .to eq(XGateway::Account.new(id: "2244994945", username: "Nora_Ships"))
    end

    it "raises X's refusal of the code as the gateway's error" do
      stub_request(:post, "https://api.x.com/2/oauth2/token").to_return(status: 400, headers: json, body: { error: "invalid_request" }.to_json)

      expect { described_class.account(code: "old", verifier: "v1", redirect_uri: "https://openstage.test/x_account/callback") }
        .to raise_error(ApplicationGateway::ClientError)
    end
  end

  it "is set up with the app's id and secret, both" do
    expect(described_class.configured?).to be(true)
    with_env("X_CLIENT_SECRET" => "") { expect(described_class.configured?).to be(false) }
  end
end
