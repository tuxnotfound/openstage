require "rails_helper"

# The landing had eight sections selling three products: a GitHub showcase (the
# comparison table), a post-writing tool (the recap section) and a network (the
# live feed). It now makes one argument in four sections.
RSpec.describe "Home layout", type: :request do
  let!(:demo) { create(:user, username: "tuxnotfound", display_name: "Tux") }

  before { create_list(:entry, 3, user: demo) }

  it "keeps the four agreed sections, in order" do
    get "/"

    order = [ "for every project you build.", "How it works", "Frequently asked questions", "rather ship than post about it." ]
    positions = order.map { |text| response.body.index(text) }

    expect(positions).to all(be_present)
    expect(positions).to eq(positions.sort)
  end

  it "drops the sections that framed it as something else" do
    get "/"

    expect(response.body).not_to include("Live public feed")
    expect(response.body).not_to include("Why Openstage")
    expect(response.body).not_to include("Everything on one page")
  end

  # A real stage showed commits alone above the fold, and builders asked what
  # Openstage was for after their preview (2026-12-10). A made-up stage, said
  # to be one, shows every number it counts, at the dashboard's width.
  it "shows a sample stage above the fold, as wide as the dashboard, and no real builder's page" do
    get "/"

    page = Nokogiri::HTML(response.body)
    expect([ page.at_css("header")["class"], page.at_css("main")["class"] ]).to eq([ "os-wide", "os-wide os-stack pt-1.5" ])
    hero = page.at_css("main section.os-hero")
    island = hero.at_css("[data-react='landing_sample']")
    props = JSON.parse(page.at_css("##{island['data-react-props']}").text)
    expect(props["states"].pluck("id")).to eq(%w[visits mrr posts launches commits])
    expect(hero.css("#hero-verbs > span").map(&:text)).to eq(props["states"].pluck("verb"))
    expect(hero.css("#hero-verbs > span.on").map(&:text)).to eq([ "counts site visits" ])
    expect(props["verbs"]).to eq("hero-verbs")
    expect(island.text.squish).to eq("Sample stage 6,344 site visits, last 30 days")
    expect(response.body).not_to include("openstage.dev/tuxnotfound", "View this stage", "os-sharebar")
  end

  it "draws the sample's post in a real draft's words and buttons" do
    get "/"

    page = Nokogiri::HTML(response.body)
    draft = JSON.parse(page.at_css("#landing-sample-props").text)["draft"]
    expect(draft["ai"]).to eq("AI wrote this from 14 commits to trailnote. Read it before it goes out under your name.")
    expect(draft["ai"]).to include(draft["commits"])
    expect(draft["buttons"]).to eq([ "Draft again", "Post entry", "Post to X" ])
  end

  it "sells projects: a line each, and what each one is" do
    get "/"

    expect(response.body).to include("Every project gets a page")
    expect(response.body).to include("Its numbers, on one chart")
  end

  # The recap picker, the week card and Make a card are gone.
  it "sells none of the removed tools" do
    travel_to Time.utc(2026, 10, 15, 12) # the new recap has the word in its season
    get "/"

    expect(response.body).not_to match(/recap|week card|make a card/i)
  end

  describe "the hero in the recap's season" do
    before { travel_to Time.utc(2026, 12, 2, 12) }

    def recap_link
      Nokogiri::HTML(response.body).at_css("main [data-recap-link]")
    end

    it "keeps the sample's hero, with a starred link to the recap beside its tag" do
      get "/"

      hero = Nokogiri::HTML(response.body).at_css("main section")
      expect([ hero["class"], hero.at_css("h1 .sr-only").text ]).to eq([ "os-hero", "Openstage counts site visits for every project you build." ])
      expect([ recap_link["href"], recap_link.text.squish ]).to eq([ "/recap", "Make your 2026 recap →" ])
      expect(recap_link.css("svg.os-twinkle").size).to eq(3)
    end

    it "leaves the stage's hero alone from February" do
      travel_to Time.utc(2027, 2, 1, 12)
      get "/"

      expect(recap_link).to be_nil
      expect(response.body).not_to include("2026 recap")
    end
  end

  it "renders the FAQ as native details so it collapses without JS" do
    get "/"
    expect(response.body).to include("<details")
    expect(response.body).to include("Frequently asked questions")
  end

  it "still serves the definition to crawlers via the FAQ and JSON-LD" do
    get "/"
    expect(response.body).to include("What is Openstage?")
    expect(response.body).to include("FAQPage")
  end

  it "shows the sample with no builder and no entry at all" do
    Entry.delete_all
    User.delete_all

    get "/"
    expect(response).to have_http_status(:success)
    expect(response.body).to include("Sample stage")
  end
end
