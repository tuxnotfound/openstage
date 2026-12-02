require "rails_helper"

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
    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("Your 2026 recap")
    stage = CGI.escape("http://www.example.com/builder?ref=card")
    expect(links).to eq([
      "/og/builder/year/2026?theme=dark", "/og/builder/year/2026?theme=dark",
      "https://twitter.com/intent/tweet?url=#{CGI.escape("http://www.example.com/builder?ref=card&theme=dark")}",
      "/og/builder/year/2026", "/og/builder/year/2026", "https://twitter.com/intent/tweet?url=#{stage}"
    ])
    expect(response.body).to include('download="openstage-2026-builder-dark.png"', 'download="openstage-2026-builder-light.png"')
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

    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("@builder's 2026 recap")
    expect(links).to include("/og/builder/year/2026?theme=dark")

    sign_in_as(create(:user, username: "other"))
    get "/dashboard/recap?username=builder"
    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("Your 2026 recap")
  end
end
