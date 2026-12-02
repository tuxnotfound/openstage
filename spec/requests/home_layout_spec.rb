require "rails_helper"

# The landing had eight sections selling three products: a GitHub showcase (the
# comparison table), a post-writing tool (the recap section) and a network (the
# live feed). It now makes one argument in four sections.
RSpec.describe "Home layout", type: :request do
  let!(:demo) { create(:user, username: "tuxnotfound", display_name: "Tux") }

  before { create_list(:entry, 3, user: demo) }

  it "keeps the four agreed sections, in order" do
    get "/"

    order = [ "Keep shipping.", "How it works", "Frequently asked questions", "rather ship than post about it." ]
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

  # The card is the live stage, so the whole card opens it, and its foot
  # names it: the landing's one link to a live stage.
  it "shows a real page above the fold, the whole card opening all of it" do
    get "/"

    page = Nokogiri::HTML(response.body)
    expect(response.body).to include("openstage.dev/tuxnotfound")
    card = page.at_css("main section .os-card[data-controller='card-link']")
    expect([ card["data-card-link-url-value"], card["data-action"] ]).to eq([ "/tuxnotfound", "click->card-link#open" ])
    expect(page.css("a").select { |link| link.text.include?("View this stage") }.size).to eq(1)
    live = card.at_css("> a[data-live-stage]")
    expect([ live.text.squish, live["href"], live["class"] ]).to eq([ "View this stage →", "/tuxnotfound", "os-link mt-3 inline-block justify-self-start text-sm" ])
    # On a wide screen the card spans the hero's first two rows as a subgrid,
    # its top in the first and "View this stage" in the second, the row of
    # the sign-in link beside it.
    expect(card["class"]).to include("lg:row-span-2", "lg:grid-rows-subgrid")
    expect(card.element_children.map(&:name)).to eq(%w[div a])
    expect(response.body).not_to include("A real Openstage page", "See a live stage")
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

    def section
      Nokogiri::HTML(response.body).at_css("main section[data-rotate-media-value]")
    end

    def slides
      section.css("[data-rotate-target='item']")
    end

    it "turns on a wide screen, every 7 seconds, from the recap to the stage's hero, which keeps the h1" do
      get "/"

      expect([ section["data-rotate-media-value"], section["data-rotate-interval-value"] ]).to eq([ "(min-width: 64rem)", "7000" ])
      recap, stage = slides
      expect([ recap.at_css("h2").text.squish, recap["class"] ]).to match([ "Your 2026 recap", include("max-lg:hidden") ])
      expect(recap.css("h2 svg.os-twinkle").size).to eq(3)
      expect([ stage.at_css("h1").text, stage["class"] ]).to match([ include("Keep shipping."), include("lg:opacity-0", "lg:pointer-events-none") ])
      dots = section.css("[data-rotate-target='dot']").map { |dot| [ dot["aria-label"], dot["aria-current"] ] }
      expect(dots).to eq([ [ "Show 2026 recap", "true" ], [ "Show Openstage", "false" ] ])
    end

    it "signs a visitor in from the recap tagged recap and brings them back to it, its pictures loaded lazily" do
      get "/"

      fields = slides.first.at_css("form[action='/auth/github']").css("input[type=hidden]").to_h { |input| [ input["name"], input["value"] ] }
      expect(fields).to include("ref" => "recap", "then" => "recap")
      expect(slides.first.css("img").map { |img| [ img["src"], img["loading"] ] }).to eq([
        [ "http://www.example.com/og/tuxnotfound/year/2026?theme=dark", "lazy" ], [ "http://www.example.com/og/tuxnotfound/year/2026", "lazy" ]
      ])
    end

    it "sends a builder signed in to their own recap" do
      sign_in_as(create(:user))
      get "/"

      expect(slides.first.at_css("a.os-btn")["href"]).to eq("/dashboard/recap")
    end

    it "leaves the stage's hero alone from February" do
      travel_to Time.utc(2027, 2, 1, 12)
      get "/"

      expect(section).to be_nil
      expect(response.body).not_to include("Your 2026")
    end
  end

  describe "demo card" do
    it "draws the page's last 30 days: the number, the colour bar and the chart, nothing more" do
      create(:entry, user: demo, entry_type: "milestone", source: "manual", title: "Rebirth begins", occurred_at: 3.weeks.ago)
      create(:entry, user: demo, repo_name: "tuxnotfound/app")

      get "/"

      card = response.body[/<div class="os-card min-w-0 cursor-pointer.*View this stage/m]
      expect(card).to include("commits, last 30 days", "os-sharebar", "os-chart")
      expect(card).not_to include("Rebirth begins", "os-disc")
    end

    # The page already leaves them out; the card showed "Merge pull request #5"
    # to Product Hunt visitors on 2026-10-20.
    it "counts merge and dependency-bump commits no more than the page does" do
      create(:entry, user: demo, title: "Merge pull request #5 from tuxnotfound/fix/weekly-email-body")
      create(:entry, user: demo, title: "Bump rack from 2.2.8 to 2.2.9")

      get "/"

      expect(response.body).to match(%r{<span class="os-num[^"]*">3</span>\s*<span[^>]*>commits, last 30 days})
      expect(response.body).not_to include("Merge pull request #5")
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

  it "degrades gracefully when the demo profile has no entries" do
    Entry.delete_all

    get "/"
    expect(response).to have_http_status(:success)
    expect(response.body).not_to include("View this stage")
  end
end
