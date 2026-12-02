require "rails_helper"

RSpec.describe "The recap's page for a visitor", type: :request do
  before { travel_to Time.utc(2026, 12, 2, 12) }

  it "shows the demo builder's recap and the sign-in that makes yours, then brings you to it" do
    create(:user, username: "tuxnotfound", display_name: "Tux")

    get "/recap"

    page = Nokogiri::HTML(response.body)
    expect(page.at_css("main h1").text.squish).to eq("Your 2026 recap")
    form = page.at_css("main form[action='/auth/github']")
    expect(form.text.squish).to eq("Make your 2026 recap")
    expect(form.css("input[type=hidden]").to_h { |input| [ input["name"], input["value"] ] }).to include("ref" => "recap", "then" => "recap")
    expect(page.css("main img").map { |img| [ img["alt"], img["loading"] ] }).to eq([ [ "Tux's 2026 recap", "lazy" ] ] * 2)
    expect(page.at_css("main a[href='/tuxnotfound']").text.squish).to eq("View Tux's stage →")
  end

  it "sends a builder signed in to their own" do
    sign_in_as(create(:user))
    get "/recap"

    expect(response).to redirect_to("/dashboard/recap")
  end

  it "opens the dashboard out of its season, as the old recap picker's links in weekly emails did" do
    travel_to Time.utc(2027, 2, 1, 12)
    get "/recap", params: { from: "weekly" }

    expect(response).to redirect_to("/dashboard")
  end
end
