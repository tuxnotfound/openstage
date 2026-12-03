require "rails_helper"

RSpec.describe "The recap's Download and Post on X buttons", type: :request do
  let(:builder) { create(:user, username: "builder") }

  before { travel_to Time.utc(2026, 12, 1, 12) }

  it "sends a builder to their own picture or to X, counting the click once a day per button and theme" do
    sign_in_as(builder)
    v = YearCards::GatherService.stamp(builder)

    2.times { get "/dashboard/recap/download?theme=dark" }
    expect(response).to redirect_to("/og/builder/year/2026?theme=dark&v=#{v}")
    get "/dashboard/recap/post?theme=sepia"
    expect(response).to redirect_to("https://twitter.com/intent/tweet?url=#{CGI.escape("http://www.example.com/builder?ref=card")}")

    expect(Event.where(user: builder, name: %w[year_card_downloaded year_card_post_clicked]).order(:name).pluck(:name, :detail))
      .to eq([ %w[year_card_downloaded dark], %w[year_card_post_clicked light] ])
  end

  it "asks a visitor to sign in first, and counts nothing" do
    get "/dashboard/recap/post"

    expect(response).to redirect_to(root_path)
    expect(Event.where(name: "year_card_post_clicked")).to be_empty
  end
end
