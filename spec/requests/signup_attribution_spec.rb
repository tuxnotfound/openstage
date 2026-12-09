require "rails_helper"

RSpec.describe "Signup attribution", type: :request do
  describe "first-touch ref capture" do
    it "remembers the first ref a visitor arrives with" do
      get "/", params: { ref: "recap" }
      expect(session[:signup_ref]).to eq("recap")

      # A later tagged link must not overwrite the first touch.
      get "/", params: { ref: "badge" }
      expect(session[:signup_ref]).to eq("recap")
    end

    it "knows the project page's button as project" do
      expect(User.normalize_ref("project")).to eq("project")
    end

    it "knows a link posted from the year card's page as card" do
      expect(User.normalize_ref("card")).to eq("card")
    end

    it "records an unknown or missing ref as direct rather than dropping it" do
      expect(User.normalize_ref("not-a-real-source")).to eq("direct")
      expect(User.normalize_ref(nil)).to eq("direct")
      expect(User.normalize_ref("")).to eq("direct")
    end

    it "accepts every ref the product actually emits" do
      User::REFS.each { |ref| expect(User.normalize_ref(ref)).to eq(ref) }
    end

    it "attributes launch-post links on any page, the blog included" do
      get "/blog", params: { ref: "launch" }
      expect(session[:signup_ref]).to eq("launch")
    end

    it "attributes each launch venue and free board to its own tag" do
      %w[peerlist producthunt devhunt saashub alternativeto].each do |venue|
        reset!
        get "/", params: { ref: venue }
        expect(session[:signup_ref]).to eq(venue)
      end
    end

    it "attributes Reddit links to their own tag" do
      get "/", params: { ref: "reddit" }
      expect(session[:signup_ref]).to eq("reddit")
    end

    it "attributes the X bio link separately from recap posts" do
      get "/", params: { ref: "bio" }
      expect(session[:signup_ref]).to eq("bio")
    end

    it "attributes links posted on X to their own tag" do
      get "/", params: { ref: "x" }
      expect(session[:signup_ref]).to eq("x")
    end

    it "reads via as ref, so buildinpublic.com's listing link counts as its own tag" do
      get "/", params: { via: "buildinpublic" }
      expect(session[:signup_ref]).to eq("buildinpublic")
    end

    it "takes ref over via when a link carries both" do
      get "/", params: { ref: "reddit", via: "buildinpublic" }
      expect(session[:signup_ref]).to eq("reddit")
    end

    it "records an unknown via as direct" do
      get "/", params: { via: "someone-else" }
      expect(session[:signup_ref]).to eq("direct")
    end

    it "does not set a ref when none is given" do
      get "/"
      expect(session[:signup_ref]).to be_nil
    end
  end

  describe "email capture" do
    it "keeps the email GitHub returns at sign-in" do
      auth = OmniAuth::AuthHash.new(
        uid: "999", info: { nickname: "newbuilder", name: "New", email: "new@example.com", image: "http://img" },
        credentials: { token: "tok" }
      )

      user = User.from_github_omniauth(auth)
      expect(user.email).to eq("new@example.com")
    end

    it "does not blank an existing email when GitHub returns none" do
      existing = create(:user, github_uid: "555", email: "kept@example.com")
      auth = OmniAuth::AuthHash.new(
        uid: "555", info: { nickname: existing.github_username, name: "X", email: nil, image: "http://img" },
        credentials: { token: "tok" }
      )

      expect(User.from_github_omniauth(auth).email).to eq("kept@example.com")
    end
  end
end
