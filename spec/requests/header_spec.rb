require "rails_helper"

RSpec.describe "The header", type: :request do
  let(:browser) { { "HTTP_USER_AGENT" => "Mozilla/5.0 (iPhone) Safari/605.1.15" } }

  def header
    Nokogiri::HTML(response.body).at_css("body > header")
  end

  def form_of(words)
    header.css("form").find { |form| form.text.squish == words }
  end

  it "offers a visitor their own stage, straight to GitHub's sign-in, and Sign in beside the links, on every page" do
    create(:user, username: "builder")

    [ "/", "/builder", "/pricing" ].each do |path|
      get path
      expect([ form_of("Make your own stage")&.[]("action"), form_of("Sign in")&.[]("action") ]).to eq([ "/auth/github", "/auth/github" ])
    end
    expect(form_of("Make your own stage").at_css("button")["class"]).to start_with("os-btn sm")
    expect(header.text).not_to include("with GitHub")
  end

  it "keeps the logo and the button on a phone, and folds the links and the theme into a menu beside them" do
    travel_to Time.utc(2026, 10, 15, 12) # out of the recap's season
    get "/"

    expect(header.at_css("nav")["class"]).to include("max-sm:hidden")
    expect(header.at_css("[data-controller='theme']").parent["class"]).to eq("max-sm:hidden")
    expect(form_of("Make your own stage")["class"]).to start_with("max-sm:ml-auto")
    expect(header.at_css("nav").text.squish).to eq("Feed Pricing Blog Sign in")

    menu = header.at_css("details[data-phone-menu]")
    expect(menu["class"]).to include("sm:hidden")
    # Under 360 px the button takes a row of its own, the menu beside the logo.
    expect(form_of("Make your own stage")["class"]).to include("max-[359px]:order-last", "max-[359px]:w-full")
    expect(header.at_css(".os-top")["class"]).to include("max-[359px]:flex-wrap")
    expect(menu.at_css("summary")["aria-label"]).to eq("Menu")
    expect(menu.css("nav a").map { |link| [ link.text, link["href"] ] }).to eq([ %w[Feed /feed], %w[Pricing /pricing], %w[Blog /blog] ])
    expect(menu.at_css("form[action='/auth/github']").text.squish).to eq("Sign in")
    expect(menu.at_css("[data-controller='theme']")).to be_present
  end

  it "stays as it was for a member" do
    sign_in_as(create(:user))
    get "/feed"

    expect(header.text).to include("Dashboard", "Your stage")
    expect(header.text).not_to include("Make your own stage", "Sign in")
  end

  it "gives a visitor a builder's page and a project's page at the landing's width, the header's and the page's" do
    user = create(:user, username: "builder")
    create(:github_repo, user: user, name: "app", full_name: "builder/app")
    create(:entry, user: user, repo_name: "builder/app", occurred_at: 1.day.ago)

    [ "/builder", "/builder/app" ].each do |path|
      get path, headers: browser

      expect(response).to have_http_status(:ok), path
      expect(header["class"]).to eq("os-wide"), path
      expect(Nokogiri::HTML(response.body).at_css("main")["class"]).to start_with("os-wide"), path
    end
  end

  it "keeps the dashboard's width for a member on every page, so the menu never moves, and the pages' width for a visitor" do
    get "/pricing", headers: browser
    expect(header["class"]).to eq("os-wrap")

    user = create(:user)
    sign_in_as(user)
    [ "/dashboard", "/feed", "/settings", "/pricing", "/#{user.username}" ].each do |path|
      get path

      expect(response).to have_http_status(:ok), path
      expect(header["class"]).to eq("os-wide"), path
    end
  end

  describe "the recap, December 1 to January 31" do
    def stars(node)
      node.css("svg.os-twinkle").map { |star| star["class"][/os-project-\d/] }
    end

    it "leads a visitor's links and the phone's menu with it, starred, and stars the closed menu" do
      travel_to Time.utc(2026, 12, 2, 12)
      get "/"

      link = header.at_css("nav a")
      expect([ link.text.squish, link["href"], stars(link) ]).to eq([ "2026 recap", "/recap", %w[os-project-1 os-project-2 os-project-3] ])
      menu = header.at_css("details[data-phone-menu]")
      expect(menu.css("nav a").map(&:text).map(&:squish)).to eq([ "2026 recap", "Feed", "Pricing", "Blog" ])
      expect(stars(menu.at_css("summary"))).to eq(%w[os-project-1])
    end

    it "names last year's in January, and is gone from February" do
      travel_to Time.utc(2027, 1, 31, 12)
      get "/"
      expect(header.at_css("nav a").text.squish).to eq("2026 recap")

      travel_to Time.utc(2027, 2, 1, 12)
      get "/"
      expect(header.text).not_to include("recap")
      expect(header.css("svg.os-twinkle")).to be_empty
    end

    it "gives a builder signed in their own, after their stage" do
      travel_to Time.utc(2026, 12, 2, 12)
      sign_in_as(create(:user, username: "builder"))
      get "/feed"

      expect(header.css("nav a").map(&:text).map(&:squish)).to eq([ "Dashboard", "Your stage ↗", "2026 recap", "Feed", "Analytics", "Settings" ])
      expect(header.at_css("nav a[href='/dashboard/recap']")).to be_present
    end
  end

  it "counts each start by the tag the visitor came with, and none of a member reconnecting" do
    get "/", params: { ref: "reddit" }, headers: browser
    post "/auth/github", headers: browser

    expect(Event.named("sign_in_start").pluck(:detail)).to eq([ "reddit" ])
    expect(response).to redirect_to("/auth/github/callback")
  end

  it "counts a start from the stage's footer under footer, unless the visitor came with a tag" do
    post "/auth/github", params: { ref: "footer" }, headers: browser
    expect(Event.named("sign_in_start").pluck(:detail)).to eq([ "footer" ])

    reset!
    get "/", params: { ref: "x" }, headers: browser
    post "/auth/github", params: { ref: "footer" }, headers: browser
    expect(Event.named("sign_in_start").pluck(:detail)).to eq(%w[footer x])
  end
end
