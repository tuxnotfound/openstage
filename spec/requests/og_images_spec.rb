require "rails_helper"

RSpec.describe "Share cards", type: :request do
  let(:user) { create(:user, username: "builder", display_name: "Bea Builder") }
  let(:avatar) { Vips::Image.black(4, 4).write_to_buffer(".png") }
  # The SVG each card was drawn from, as the request drew it.
  let(:drawn) { [] }

  before do
    allow(Vips::Image).to receive(:svgload_buffer).and_wrap_original do |load, svg|
      drawn << svg
      load.call(svg)
    end
    stub_request(:get, %r{\Ahttps://avatars\.githubusercontent\.com/}).to_return(status: 200, headers: { "Content-Type" => "image/png" }, body: avatar)
  end

  def card_size
    image = Vips::Image.new_from_buffer(response.body, "")
    [ response.media_type, image.width, image.height ]
  end

  def with_projects
    create(:github_repo, user: user, full_name: "builder/app", description: "A tool for builders.", homepage: "https://app.example")
    create(:github_repo, user: user, full_name: "builder/side")
    2.times { |i| create(:entry, user: user, repo_name: "builder/app", occurred_at: (i + 1).days.ago) }
    create(:entry, user: user, repo_name: "builder/side", occurred_at: 3.days.ago)
  end

  describe "a builder's page" do
    before { with_projects }

    it "draws who they are and their projects, each with its commits, as a 1200 by 630 PNG" do
      get "/og/builder"

      expect(response).to have_http_status(:ok)
      expect(card_size).to eq([ "image/png", 1200, 630 ])
      expect(drawn.last).to include("Bea Builder", "@builder · 2 projects", ">app<", ">side<", "Commits per week, last 12 months")
      expect(drawn.last).to include("data:image/png;base64,")
    end

    it "draws a project whose builder hides its commits with no share, no line and no count, and no caption for lines none draws" do
      user.github_repos.find_by!(full_name: "builder/app").update!(hidden_numbers: [ "commits" ])

      get "/og/builder"

      expect(drawn.last).to include(">app<", ">side<", "Commits per week, last 12 months")
      expect(drawn.last.scan(%(stroke-width="5")).size).to eq(1)
      expect(drawn.last.scan(/y="196" width="[\d.]+" height="16" fill=/).size).to eq(1)
      expect(drawn.last).to include(">1</text>")
      expect(drawn.last).not_to include(">2</text>")

      user.github_repos.find_by!(full_name: "builder/side").update!(hidden_numbers: [ "commits" ])
      get "/og/builder"

      expect(drawn.last).to include(">app<", ">side<")
      expect(drawn.last).not_to include("Commits per week", %(stroke-width="5"), %(y="196"), ">1</text>")
    end

    it "draws the builder's initials when GitHub gives no avatar" do
      stub_request(:get, %r{\Ahttps://avatars\.githubusercontent\.com/}).to_return(status: 404)

      get "/og/builder"

      expect(response).to have_http_status(:ok)
      expect(drawn.last).to include(">BB<")
      expect(drawn.last).not_to include("data:image")
    end

    it "answers 404 for a builder who does not exist" do
      get "/og/nobody"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "a project's page" do
    before { with_projects }

    it "draws what the project is, who builds it, its status and its commits" do
      get "/og/builder/APP"

      expect(response).to have_http_status(:ok)
      expect(card_size).to eq([ "image/png", 1200, 630 ])
      expect(drawn.last).to include(">app<", "Bea Builder", ">Live<", "A tool for builders.", "commits in 12 months")
    end

    it "draws a project whose builder hides its commits with its name and words, and neither its commits nor its line" do
      user.github_repos.find_by!(full_name: "builder/app").update!(hidden_numbers: [ "commits" ])

      get "/og/builder/app"

      expect(response).to have_http_status(:ok)
      expect(drawn.last).to include(">app<", "Bea Builder", ">Live<", "A tool for builders.")
      expect(drawn.last).not_to include("commit", %(fill-opacity="0.16"), %(stroke-width="6"))
    end

    it "draws a project past the tenth with no mark, its name where the mark was, and its line in ink" do
      8.times { |i| create(:entry, user: user, repo_name: "builder/p#{i}", occurred_at: 2.days.ago) }
      create(:github_repo, user: user, full_name: "builder/zz", name: "zz")
      create(:entry, user: user, repo_name: "builder/zz", occurred_at: 2.days.ago)

      get "/og/builder/zz"

      expect(response).to have_http_status(:ok)
      expect(drawn.last).not_to include(%(rx="9"))
      expect(drawn.last).to include(%(x="64" y="120"), %(stroke="#{ShareCardHelper::INK}" stroke-width="6"))
    end

    it "answers 404 for a name that is no project of theirs" do
      get "/og/builder/nope"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "a blog post" do
    let(:post) { BlogPost.all.find(&:chart) }
    let(:other) { BlogPost.all.reject(&:chart).first }

    it "draws its title, and the line of the project it is about" do
      owner, repo = post.chart.split("/")
      builder = create(:user, username: owner)
      create(:entry, user: builder, repo_name: "#{owner}/#{repo}", occurred_at: 2.days.ago)

      get "/og/blog/#{post.slug}"

      expect(card_size).to eq([ "image/png", 1200, 630 ])
      expect(drawn.last).to include(post.title.split.first(3).join(" "), "#{repo}, commits per week")
    end

    it "draws what a post says, and not the line, while the builder of its project hides its commits" do
      owner, repo = post.chart.split("/")
      builder = create(:user, username: owner)
      create(:github_repo, user: builder, full_name: "#{owner}/#{repo}", name: repo, hidden_numbers: [ "commits" ])
      create(:entry, user: builder, repo_name: "#{owner}/#{repo}", occurred_at: 2.days.ago)

      get "/og/blog/#{post.slug}"

      expect(response).to have_http_status(:ok)
      expect(drawn.last).to include(ERB::Util.html_escape(post.description.split.first(4).join(" ")))
      expect(drawn.last).not_to include("commits per week", %(fill-opacity="0.16"))
    end

    it "draws what a post says when it is about no one project" do
      get "/og/blog/#{other.slug}"

      expect(response).to have_http_status(:ok)
      expect(drawn.last).to include(other.description.split.first(4).join(" "))
    end

    it "answers 404 for a post that does not exist" do
      get "/og/blog/nope"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "every other page" do
    it "draws the landing's headline over the demo page's lines" do
      demo = create(:user, username: "tuxnotfound")
      create(:entry, user: demo, repo_name: "tuxnotfound/openstage", occurred_at: 2.days.ago)

      get "/og"

      expect(card_size).to eq([ "image/png", 1200, 630 ])
      expect(drawn.last).to include(*HomeHelper::TAGLINE, "<polyline")
    end

    it "draws no line for a project whose builder hides its commits, and none at all with only those" do
      demo = create(:user, username: "tuxnotfound")
      create(:github_repo, user: demo, full_name: "tuxnotfound/app", hidden_numbers: [ "commits" ])
      create(:entry, user: demo, repo_name: "tuxnotfound/app", occurred_at: 2.days.ago)
      site = create(:entry, user: demo, repo_name: "tuxnotfound/site", occurred_at: 3.days.ago)

      get "/og"
      expect(drawn.last.scan("<polyline").size).to eq(1)

      site.destroy!
      get "/og"
      expect(drawn.last).not_to include("<polyline")
    end

    it "draws the headline alone without a demo page" do
      get "/og"

      expect(response).to have_http_status(:ok)
      expect(drawn.last).to include(*HomeHelper::TAGLINE)
      expect(drawn.last).not_to include("<polyline")
    end
  end

  it "sends the headline card kept as a file when drawing fails, and reports why" do
    allow(Vips::Image).to receive(:svgload_buffer).and_raise(Vips::Error, "unable to load from buffer")
    allow(Rails.error).to receive(:report)

    get "/og"

    expect(response).to redirect_to("/og-default.png")
    expect(Rails.error).to have_received(:report).with(instance_of(Vips::Error))
  end

  describe "a builder's year" do
    let(:lisbon) { Time.find_zone("Europe/Lisbon") }

    before do
      travel_to Time.utc(2026, 11, 30, 12)
      user.update!(time_zone: "Europe/Lisbon")
      create(:github_repo, user: user, full_name: "builder/app")
      create(:github_repo, user: user, full_name: "builder/side")
    end

    # A commit on each of `days` days of March, at `hour` in the builder's zone.
    def commits(repo, days:, hour:)
      days.times { |i| create(:entry, user: user, repo_name: repo, occurred_at: lisbon.local(2026, 3, 1 + i, hour)) }
    end

    it "names the year from the hours of the commits visitors see, in the builder's zone, as a 1200 by 630 PNG" do
      commits("builder/app", days: 20, hour: 21)
      commits("builder/side", days: 8, hour: 10)

      get "/og/builder/year/2026"

      expect(response).to have_http_status(:ok)
      expect(card_size).to eq([ "image/png", 1200, 630 ])
      expect(drawn.last).to include("Bea Builder", "openstage.dev/builder", ">2026<", "The Night Owl", "20 of 28 commits between 7 PM and 4 AM",
                                    ">71%</tspan> app", ">29%</tspan> side", ">20<", "days in a row", ">2<", ">projects<")
      expect(drawn.last).not_to include(">commits<")
    end

    it "leaves out the commits of a project whose builder hides them" do
      commits("builder/app", days: 20, hour: 21)
      commits("builder/side", days: 8, hour: 10)
      user.github_repos.find_by!(full_name: "builder/side").update!(hidden_numbers: [ "commits" ])

      get "/og/builder/year/2026"

      expect(drawn.last).to include("20 of 20 commits between 7 PM and 4 AM", ">100%</tspan> app")
      expect(drawn.last).not_to include("side")
    end

    it "draws the stage's chart of the year along the card's bottom quarter" do
      commits("builder/app", days: 20, hour: 21)

      get "/og/builder/year/2026"

      lines = drawn.last.scan(/<path d="([^"]+)" fill="none" stroke="[^"]+" stroke-width="4.5"/).flatten
      heights = lines.flat_map { |d| d.scan(/-?[\d.]+ (-?[\d.]+)/).flatten.map(&:to_f) }
      expect(lines).to be_present
      expect(heights).to all(be_between(472.5, 630))
    end

    it "draws the year in the app's dark colours when asked" do
      commits("builder/app", days: 20, hour: 21)

      get "/og/builder/year/2026?theme=dark"

      expect(card_size).to eq([ "image/png", 1200, 630 ])
      expect(drawn.last).to include('<rect width="1200" height="630" fill="#0E0F12"/>', 'fill="#F3F4F6"', "#3987e5")
      expect(drawn.last).not_to include("#2f6ee0")
    end

    it "keeps the finished picture until the builder's work changes, so both themes count the same commits" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      commits("builder/app", days: 20, hour: 21)
      get "/og/builder/year/2026?theme=dark"
      first = response.body

      allow(YearCards::GatherService).to receive(:new).and_call_original
      get "/og/builder/year/2026?theme=dark"
      expect(response.body).to eq(first)
      expect(response.headers["Cache-Control"]).to include("max-age=3600", "public")
      expect(YearCards::GatherService).not_to have_received(:new)

      travel 1.minute
      create(:entry, user: user, repo_name: "builder/app", occurred_at: lisbon.local(2026, 3, 25, 21))
      get "/og/builder/year/2026?theme=dark"
      expect(YearCards::GatherService).to have_received(:new).once
      expect(drawn.last).to include("21 of 21 commits between 7 PM and 4 AM")

      get "/og/builder/year/2026"
      expect(drawn.last).to include("21 of 21 commits between 7 PM and 4 AM")
    end

    it "has no card for a year with no name, or one not begun" do
      commits("builder/app", days: 19, hour: 21)

      get "/og/builder/year/2026"
      expect(response).to have_http_status(:not_found)

      commits("builder/side", days: 1, hour: 21)
      get "/og/builder/year/2027"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the pages' share tags" do
    def shared
      Nokogiri::HTML(response.body).css("meta[property='og:image'], meta[name='twitter:image']").map { |meta| meta["content"] }.uniq
    end

    it "point a link posted from the year card's page at that card, in the theme picked, while the year earns one" do
      travel_to Time.utc(2026, 12, 1, 12)
      with_projects
      version = SeoHelper::SHARE_CARD_VERSION

      get "/builder?ref=card&theme=dark"
      expect(shared).to eq([ "http://www.example.com/og/builder?v=#{version}" ])

      20.times { |i| create(:entry, user: user, repo_name: "builder/app", occurred_at: Time.utc(2026, 3, 1 + i, 21)) }

      get "/builder?ref=card&theme=dark"
      expect(shared).to eq([ "http://www.example.com/og/builder/year/2026?theme=dark&v=#{version}" ])

      get "/builder?ref=card"
      expect(shared).to eq([ "http://www.example.com/og/builder/year/2026?v=#{version}" ])

      get "/builder?ref=card", headers: { "Accept" => "*/*", "User-Agent" => "Twitterbot/1.0" }
      expect(shared).to eq([ "http://www.example.com/og/builder/year/2026?v=#{version}" ])

      get "/builder"
      expect(shared).to eq([ "http://www.example.com/og/builder?v=#{version}" ])
    end

    it "point a builder's page and a post at their own cards, and the rest at the site's" do
      with_projects
      post = BlogPost.all.first

      get "/builder"
      expect(shared).to eq([ "http://www.example.com/og/builder?v=#{SeoHelper::SHARE_CARD_VERSION}" ])

      get "/blog/#{post.slug}"
      expect(shared).to eq([ "http://www.example.com/og/blog/#{post.slug}?v=#{SeoHelper::SHARE_CARD_VERSION}" ])

      get "/pricing"
      expect(shared).to eq([ "http://www.example.com/og?v=#{SeoHelper::SHARE_CARD_VERSION}" ])
    end
  end
end
