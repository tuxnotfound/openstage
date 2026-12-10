require "base64"
require "digest"

# X's own API, for Post to X: the X account a builder lets Openstage read,
# on X's page, through OAuth 2.0 with PKCE. Openstage asks to read the
# account and nothing more, reads it once, and keeps no token. Needs the X
# app's client id and secret, and the callback registered there to match
# the one sent here exactly. X bills the read of the account, about a cent.
class XGateway < ApplicationGateway
  AUTHORIZE = "https://x.com/i/oauth2/authorize".freeze
  # GET /2/users/me takes both (docs.x.com, user-lookup-me).
  SCOPES = "tweet.read users.read".freeze

  Account = Data.define(:id, :username)

  def self.configured?
    ENV["X_CLIENT_ID"].present? && ENV["X_CLIENT_SECRET"].present?
  end

  # X's page that asks the builder to let Openstage read their account, and
  # sends them back to redirect_uri with a code and the state given here.
  # verifier: the secret only Openstage holds, sent as its SHA-256 now and
  # whole with the code.
  def self.authorize_url(redirect_uri:, state:, verifier:)
    query = { response_type: "code", client_id: ENV.fetch("X_CLIENT_ID"), redirect_uri: redirect_uri, scope: SCOPES, state: state,
              code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false), code_challenge_method: "S256" }
    "#{AUTHORIZE}?#{query.map { |key, value| "#{key}=#{ERB::Util.url_encode(value)}" }.join('&')}"
  end

  # The account that let Openstage read it: the code X sent back, traded for
  # a token, which reads the account once and is dropped.
  def self.account(code:, verifier:, redirect_uri:)
    token = post("/2/oauth2/token", form: { code: code, grant_type: "authorization_code", redirect_uri: redirect_uri, code_verifier: verifier },
                                    headers: { "Authorization" => "Basic #{Base64.strict_encode64("#{ENV.fetch('X_CLIENT_ID')}:#{ENV.fetch('X_CLIENT_SECRET')}")}" })
    me = get("/2/users/me", headers: { "Authorization" => "Bearer #{token[:access_token]}" })[:data]
    Account.new(id: me[:id].to_s, username: me[:username].to_s)
  end

  def self.base_url
    "https://api.x.com"
  end
  private_class_method :base_url
end
