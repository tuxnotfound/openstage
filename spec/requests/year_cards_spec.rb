require "rails_helper"

RSpec.describe "A builder's year card page", type: :request do
  let(:owner) { create(:user, github_username: "tuxnotfound", username: "tuxnotfound", time_zone: "Europe/Lisbon") }
  let(:builder) { create(:user, username: "builder", time_zone: "Europe/Lisbon") }
  let(:lisbon) { Time.find_zone("Europe/Lisbon") }

  before do
    travel_to Time.utc(2026, 12, 1, 12)
    stub_request(:get, %r{\Ahttps://avatars\.githubusercontent\.com/}).to_return(status: 404)
  end

  def year_of(user, commits:)
    create(:github_repo, user: user, full_name: "#{user.username}/app")
    commits.times { |i| create(:entry, user: user, repo_name: "#{user.username}/app", occurred_at: lisbon.local(2026, 3, 1 + i, 21)) }
  end

  def links
    Nokogiri::HTML(response.body).css("main a, main img").map { |node| node["href"] || node["src"] }
  end

  it "404s when signed out, and for any builder but the owner until it launches" do
    get "/dashboard/year-card"
    expect(response).to have_http_status(:not_found)

    sign_in_as(builder)
    get "/dashboard/year-card"
    expect(response).to have_http_status(:not_found)
  end

  it "shows the owner their card dark and light, each to download and to post on X with only their stage's link" do
    year_of(owner, commits: 20)
    sign_in_as(owner)

    get "/dashboard/year-card"

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("Your 2026 card")
    stage = CGI.escape("http://www.example.com/tuxnotfound?ref=card")
    expect(links).to eq([
      "/og/tuxnotfound/year/2026?theme=dark", "/og/tuxnotfound/year/2026?theme=dark",
      "https://twitter.com/intent/tweet?url=#{CGI.escape("http://www.example.com/tuxnotfound?ref=card&theme=dark")}",
      "/og/tuxnotfound/year/2026", "/og/tuxnotfound/year/2026", "https://twitter.com/intent/tweet?url=#{stage}"
    ])
    expect(response.body).to include('download="openstage-2026-tuxnotfound-dark.png"', 'download="openstage-2026-tuxnotfound-light.png"')
  end

  it "says what a year needs when it has no card yet" do
    year_of(owner, commits: 19)
    sign_in_as(owner)

    get "/dashboard/year-card"

    expect(response.body).to include("No card for 2026 yet. A year earns one with 20 commits visitors can see, 4 things shipped or 4 published.")
    expect(links).to be_empty
  end

  it "lets the owner open another builder's card, the name in any case" do
    year_of(builder, commits: 20)
    sign_in_as(owner)

    get "/dashboard/year-card?username=BUILDER"

    expect(Nokogiri::HTML(response.body).at("main h1").text).to eq("@builder's 2026 card")
    expect(links).to include("/og/builder/year/2026?theme=dark")
  end
end
