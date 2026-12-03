require "rails_helper"
require "support/revenue_data"

RSpec.describe "A builder's recap page", type: :request do
  let(:owner) { create(:user, github_username: "tuxnotfound", username: "tuxnotfound", time_zone: "Europe/Lisbon") }
  let(:builder) { create(:user, username: "builder", time_zone: "Europe/Lisbon") }
  let(:lisbon) { Time.find_zone("Europe/Lisbon") }

  before do
    travel_to Time.utc(2026, 12, 1, 12)
    stub_request(:get, %r{\Ahttps://avatars\.githubusercontent\.com/}).to_return(status: 404)
  end

  def year_of(user, commits:)
    user.sync_logs.create!(source: "github", status: "success", ran_at: Time.current)
    create(:github_repo, user: user, full_name: "#{user.username}/app")
    commits.times { |i| create(:entry, user: user, repo_name: "#{user.username}/app", occurred_at: lisbon.local(2026, 3, 1 + i, 21)) }
  end

  def links
    Nokogiri::HTML(response.body).css("main a, main img").map { |node| node["href"] || node["src"] }
  end

  it "asks a visitor to sign in first, and brings them back to it" do
    year_of(builder, commits: 20)

    get "/dashboard/recap"
    expect(response).to redirect_to(root_path)

    sign_in_as(builder)
    expect(response).to redirect_to("/dashboard/recap")
  end

  it "shows a builder their recap dark and light, each to download and to post on X with only their stage's link" do
    year_of(builder, commits: 20)
    sign_in_as(builder)

    get "/dashboard/recap"

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("Here's your 2026")
    stage = CGI.escape("http://www.example.com/builder?ref=card")
    v = YearCards::GatherService.stamp(builder)
    expect(links).to eq([
      "/og/builder/year/2026?theme=dark&v=#{v}", "/dashboard/recap/download?theme=dark", "/dashboard/recap/post?theme=dark",
      "/og/builder/year/2026?v=#{v}", "/dashboard/recap/download", "/dashboard/recap/post"
    ])
    expect(response.body).to include('download="openstage-2026-builder-dark.png"', 'download="openstage-2026-builder-light.png"')

    get "/dashboard/recap/download?theme=dark"
    expect(response).to redirect_to("/og/builder/year/2026?theme=dark&v=#{v}")
    get "/dashboard/recap/post?theme=dark"
    expect(response).to redirect_to("https://twitter.com/intent/tweet?url=#{CGI.escape("http://www.example.com/builder?ref=card&theme=dark")}")
    get "/dashboard/recap/download"
    expect(response).to redirect_to("/og/builder/year/2026?v=#{v}")
    get "/dashboard/recap/post"
    expect(response).to redirect_to("https://twitter.com/intent/tweet?url=#{stage}")
  end

  it "counts a builder opening their recap and each button's clicks, once a day, and never the owner's look at theirs" do
    year_of(builder, commits: 20)
    sign_in_as(builder)
    counted = -> { Event.where(user: builder).order(:name, :detail, :day).pluck(:name, :detail, :day).reject { _1.first == "seen" } }

    2.times { get "/dashboard/recap" }
    2.times { get "/dashboard/recap/download?theme=dark" }
    get "/dashboard/recap/post"
    travel 1.day
    get "/dashboard/recap"

    today = Date.new(2026, 12, 1)
    expect(counted.call).to eq([
      [ "year_card_downloaded", "dark", today ], [ "year_card_opened", "2026", today ], [ "year_card_opened", "2026", today + 1 ],
      [ "year_card_post_clicked", "light", today ]
    ])

    sign_in_as(owner)
    get "/dashboard/recap?username=builder"
    expect(links).to include("https://twitter.com/intent/tweet?url=#{CGI.escape("http://www.example.com/builder?ref=card")}")
    expect(Event.where(name: "year_card_opened").where.not(user: builder)).to be_empty
  end

  it "tells the year before its pictures, as visitors see it, in the builder's zone" do
    year_of(builder, commits: 20)
    create(:entry, user: builder, source: "manual", entry_type: "shipped", title: "Public beta", repo_name: "builder/app", occurred_at: lisbon.local(2026, 4, 2, 12))
    create(:entry, user: builder, source: "manual", entry_type: "released", title: "Version 2", repo_name: "builder/app", occurred_at: lisbon.local(2026, 9, 9, 12))
    create(:entry, user: builder, source: "manual", entry_type: "shipped", title: "A hidden one", repo_name: "builder/app",
                   occurred_at: lisbon.local(2026, 10, 1, 12), hidden: true)
    sign_in_as(builder)

    get "/dashboard/recap"

    page = Nokogiri::HTML(response.body)
    text = ->(id) { page.at_css("section[aria-labelledby='#{id}']").text.squish }
    expect(page.at_css("main h1 + p").text).to eq("20 commits to 1 project, on 23 days.")
    expect(text["top-projects"]).to eq("Top projects app 20 100%")
    expect(text["when-you-build"]).to start_with("When you build 9 PM 20 commits between 9 PM and 10 PM. Sundays were the busiest days.")
    expect(page.css("section[aria-labelledby='when-you-build'] [title]").map { _1["title"] }).to include("9 PM: 20 commits", "3 AM: 0 commits", "Sunday: 3 commits")
    expect(text["biggest-month"]).to eq("Biggest month March 20 commits")
    expect(text["days-in-a-row"]).to eq("Most days in a row 20 days March 1 to March 20")
    expect(text["biggest-day"]).to eq("Biggest day March 1 1 commit")
    expect(text["shipped"]).to eq("Shipped 3 times First Public beta April 2 Latest Version 2 September 9")
    expect(page.css("main h2").map(&:text)).to include("Share your recap")
  end

  describe "the builder's own MRR and site visits" do
    def section(id)
      Nokogiri::HTML(response.body).at_css("section[aria-labelledby='#{id}']")&.text&.squish
    end

    before do
      year_of(builder, commits: 20)
      app = builder.github_repos.find_by!(full_name: "builder/app")
      app.update!(site_source: "script", site_set_up_at: Time.utc(2026, 8, 27))
      app.site_visit_days.create!(day: Date.new(2026, 8, 27), visits: 40, visitors: 9)
      app.site_visit_days.create!(day: Date.new(2026, 10, 14), visits: 377, visitors: 120)
      side = create(:github_repo, user: builder, full_name: "builder/side", site_source: "script", site_set_up_at: Time.utc(2026, 9, 1))
      side.site_visit_days.create!(day: Date.new(2026, 9, 2), visits: 500, visitors: 50)
      product = builder.revenue_accounts.create!(provider: "stripe", api_key: "rk_test_ok", read_at: Time.current, read_through: Date.new(2026, 12, 1))
                       .revenue_products.create!(external_id: "prod_m", name: "Monthly", github_repo: app)
      revenue_day(product, day: Date.new(2026, 1, 1), mrr: 1_200, subscriptions: 2)
      revenue_day(product, day: Date.new(2026, 12, 1), mrr: 8_400, subscriptions: 12)
    end

    it "tells them on the builder's page as their analytics counts them, Free counting one project's site visits" do
      sign_in_as(builder)
      get "/dashboard/recap"

      expect(section("mrr")).to eq("MRR $84 Up from $12 on January 1. 12 paying customers.")
      expect(section("site-visits")).to eq("Site visits 417 Counted since August 27. Most in a day: 377, on October 14.")

      builder.update!(pro: true)
      get "/dashboard/recap"
      expect(section("site-visits")).to eq("Site visits 917 Counted since August 27. Most in a day: 500, on September 2.")
    end

    it "keeps them off another builder's page, the owner's view included" do
      sign_in_as(owner)
      get "/dashboard/recap?username=builder"

      expect(section("top-projects")).to be_present
      expect([ section("mrr"), section("site-visits") ]).to eq([ nil, nil ])
    end
  end

  it "opens a posted recap's link on that recap, atop the builder's stage, with the way to make yours, in its season" do
    year_of(builder, commits: 20)
    panel = -> { Nokogiri::HTML(response.body).at_css("main [data-posted-recap]") }

    get "/builder?ref=card&theme=dark"

    expect(panel.call.at_css("h2").text.squish).to eq("#{builder.display_name}'s 2026 recap")
    expect(panel.call.at_css("img")["src"]).to eq("http://www.example.com/og/builder/year/2026?theme=dark")
    fields = panel.call.at_css("form[action='/auth/github']").css("input[type=hidden]").to_h { |input| [ input["name"], input["value"] ] }
    expect(fields).to include("ref" => "card", "then" => "recap")
    expect(Nokogiri::HTML(response.body).at_css("main h1").text).to include(builder.display_name)

    get "/builder"
    expect(panel.call).to be_nil

    travel_to Time.utc(2026, 11, 30, 12)
    get "/builder?ref=card"
    expect(panel.call).to be_nil
  end

  it "counts a posted link's visit for its builder, once a day, from signed-out people only" do
    year_of(builder, commits: 20)
    browser = { "HTTP_USER_AGENT" => "Mozilla/5.0 (Macintosh) Safari/605.1.15" }
    visits = -> { Event.where(name: "year_card_visit").pluck(:user_id, :day) }

    get "/builder?ref=card", headers: { "HTTP_USER_AGENT" => "Twitterbot/1.0" }
    get "/builder", headers: browser
    sign_in_as(owner)
    get "/builder?ref=card", headers: browser
    expect(visits.call).to be_empty

    reset!
    2.times { get "/builder?ref=card", headers: browser }
    expect(visits.call).to eq([ [ builder.id, Date.new(2026, 12, 1) ] ])

    travel 1.day
    get "/builder?ref=card", headers: browser
    expect(visits.call.size).to eq(2)
  end

  it "says what a year needs when it has no recap yet" do
    year_of(builder, commits: 19)
    sign_in_as(builder)

    get "/dashboard/recap"

    expect(response.body).to include("No recap for 2026 yet. A year earns one with 20 commits visitors can see, 4 things shipped or 4 published.")
    expect(links).to be_empty
  end

  it "says the history is still syncing, and refreshes, until the first sync has logged" do
    sign_in_as(builder)

    get "/dashboard/recap"

    expect(response.body).to include("data-syncing", 'http-equiv="refresh"')
    expect(response.body).not_to include("No recap for 2026 yet")
  end

  it "lets the owner open another builder's recap, the name in any case, and nobody else" do
    year_of(builder, commits: 20)
    sign_in_as(owner)

    get "/dashboard/recap?username=BUILDER"

    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("Here's @builder's 2026")
    expect(links).to include("/og/builder/year/2026?theme=dark&v=#{YearCards::GatherService.stamp(builder)}")

    sign_in_as(create(:user, username: "other"))
    get "/dashboard/recap?username=builder"
    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("Your 2026 recap")
  end
end
