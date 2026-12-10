require "rails_helper"

RSpec.describe "Project pages", type: :request do
  let(:user) { create(:user, username: "builder", display_name: "Bea") }

  before do
    create(:github_repo, user: user, full_name: "builder/side.app", name: "side.app", description: "A small app.", homepage: "https://side.example")
    create(:entry, user: user, repo_name: "builder/side.app", title: "Ship the form")
    create(:entry, user: user, repo_name: "builder/other", title: "Other work")
    create(:entry, user: user, repo_name: "builder/side.app", entry_type: "milestone", source: "manual", title: "Launched it", body: "In my words.")
  end

  it "shows the project: what it is, its commits, what's new and the other projects" do
    get "/builder/side.app"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("A small app.", "Visit side.example", "Ship the form", "Launched it", "In my words.")
    expect(response.body).to include(%(href="/builder/other"))
    expect(response.body).not_to include("Other work")
  end

  it "ends on the button that makes a visitor's own stage, tagged project, unless its builder is on Pro or the visitor a member" do
    get "/builder/side.app"
    invite = Nokogiri::HTML(response.body).at_css("[data-invite]")
    expect(invite.text.squish).to eq("Give your projects a page like this one. It fills itself from GitHub. Make your own stage")
    expect(invite.at_css("form[action='/auth/github'] input[name='ref'][value='project']")).to be_present

    user.update!(pro: true)
    get "/builder/side.app"
    expect(response.body).not_to include("data-invite")

    user.update!(pro: false)
    sign_in_as(create(:user))
    get "/builder/side.app"
    expect(response.body).not_to include("data-invite")
  end

  it "links All commits on GitHub to the repo's commits, and to nothing for a private repo" do
    get "/builder/side.app"

    expect(all_commits_link["href"]).to eq("https://github.com/builder/side.app/commits")

    user.github_repos.find_by(full_name: "builder/side.app").update!(private_repo: true, included: true)
    get "/builder/side.app"

    expect(all_commits_link).to be_nil
  end

  def all_commits_link
    Nokogiri::HTML(response.body).at_xpath("//section[@aria-labelledby='recent-commits']//a[text()='All commits on GitHub']")
  end

  it "asks search engines not to count its Visit button as a vote for the website the builder typed" do
    get "/builder/side.app"

    visit = Nokogiri::HTML(response.body).at_xpath("//a[starts-with(normalize-space(.), 'Visit side.example')]")
    expect(visit["rel"]).to eq("ugc nofollow noopener")
  end

  it "leaves out of More from the project in view, and a repo of its name under another owner, whose address opens this page too" do
    create(:entry, user: user, repo_name: "acme/side.app")

    get "/builder/side.app"

    links = Nokogiri::HTML(response.body).xpath("//h2[starts-with(text(), 'More from')]/following-sibling::ul[1]//a")
    expect(links.map { |link| link["href"] }).to eq([ "/builder/other" ])
  end

  it "lists what it shipped and published in the window in What's new, as the builder's page does, each where its mark leads" do
    create(:entry, user: user, repo_name: "builder/side.app", title: "An older commit", occurred_at: 4.days.ago)
    older = create(:entry, user: user, repo_name: "builder/side.app", entry_type: "note", source: "manual", title: "An older note", occurred_at: 3.days.ago)

    get "/builder/side.app"

    page = Nokogiri::HTML(response.body)
    news = page.at_css("section#whats-new-panel[aria-labelledby='whats-new']")
    rows = news.css(".os-row")
    expect(rows.map { |row| [ row.name, row["open"] ] }).to eq([ [ "details", "open" ], [ "div", nil ] ])
    expect(rows.first.text.squish).to include("Milestone Launched it", "In my words.")
    expect(rows.last.text.squish).to eq("#{older.occurred_at.strftime('%b %-d')} Published An older note")
    expect(news.text).not_to include("side.app")
    expect(page.css("section[aria-labelledby='what-shipped']")).to be_empty
    targets = page.css(".os-chart a[href^='#entry-']").map { |link| news.at_css(link["href"]) }
    expect(targets.size).to eq(2)
    expect(targets).to all(be_present)
    expect(JSON.parse(page.at_css("#progress-props").text)).to include("shippedTarget" => "whats-new-panel")
  end

  it "names the other builders whose pages show the same repo, busiest first, each linked to their page for it" do
    ada = create(:user, username: "ada")
    2.times { |i| create(:entry, user: ada, repo_name: "builder/side.app", title: "Ada's work #{i}") }
    cy = create(:user, username: "cy")
    create(:entry, user: cy, repo_name: "builder/side.app", title: "Cy's work")
    create(:entry, user: create(:user, username: "gone", deleted_at: 1.day.ago), repo_name: "builder/side.app")
    create(:entry, user: create(:user, username: "quiet"), repo_name: "builder/side.app", visibility: :private_entry)

    get "/builder/side.app"

    rows = Nokogiri::HTML(response.body).xpath("//h2[text()='Also building this']/following-sibling::ul[1]//a")
    expect(rows.map { |row| [ row.text.squish, row["href"] ] }).to eq([ [ "@ada 2 commits", "/ada/side.app" ], [ "@cy 1 commit", "/cy/side.app" ] ])
  end

  describe "a project whose builder hides its commits" do
    def html
      Nokogiri::HTML(response.body)
    end

    def tags
      html.css("section[aria-label='side.app'] .os-tag").map { |tag| tag.text.squish }
    end

    def details
      html.css("aside dl > div").map { |row| row.text.squish }
    end

    def more_from
      html.xpath("//h2[starts-with(text(), 'More from')]/following-sibling::ul[1]//a").map { |row| row.text.squish }
    end

    it "shows no last commit, no count of them, no first commit and none of their messages, and keeps its milestones" do
      get "/builder/side.app"
      expect(tags).to include("Last commit today")
      expect(details).to eq([ "Commits, all time 1", "First commit #{Time.current.strftime('%b %-d, %Y')}", "Shipped and published 1", "Website side.example" ])
      expect(response.body).to include("Recent commits", "Ship the form")

      user.github_repos.find_by!(full_name: "builder/side.app").update!(hidden_numbers: [ "commits" ])
      get "/builder/side.app"

      expect(tags).to eq([ "Live", "Public repo" ])
      expect(details).to eq([ "Shipped and published 1", "Website side.example" ])
      expect(response.body).not_to include("Recent commits", "Ship the form")
      expect(response.body).to include("Launched it", "In my words.")
    end

    it "dates nothing from them: All time starts where what visitors see starts, on its page and the builder's" do
      user.github_repos.find_by!(full_name: "builder/side.app").update!(hidden_numbers: [ "commits" ])
      create(:entry, user: user, repo_name: "builder/side.app", occurred_at: Time.utc(2025, 3, 3))

      [ "/builder/side.app", "/builder" ].each do |page|
        get page, params: { range: "all" }
        expect(response.body).not_to include("2025")
      end
      get "/api/progress/builder", params: { project: "builder/side.app", range: "all" }
      expect(response.body).not_to include("2025")
    end

    it "lists it under More from on another project's page with no last-commit time" do
      create(:github_repo, user: user, full_name: "builder/other", name: "other", hidden_numbers: [ "commits" ])
      create(:entry, user: user, repo_name: "builder/third", occurred_at: 3.days.ago)

      get "/builder/side.app"

      expect(more_from).to eq([ "other", "third 3 days ago" ])
    end

    it "leaves out the Details it had nothing else for, the panel named by what stays" do
      user.github_repos.find_by!(full_name: "builder/side.app").update!(hidden_numbers: [ "commits" ], homepage: nil)
      user.entries.where(entry_type: "milestone").destroy_all

      get "/builder/side.app"

      expect(html.at_css("h2#details")).to be_nil
      expect(html.at_css("aside")["aria-labelledby"]).to eq("more-from")
      expect(more_from).to eq([ "other today" ])

      user.entries.where(repo_name: "builder/other").destroy_all
      get "/builder/side.app"

      expect(html.at_css("aside")).to be_nil
    end

    it "counts no commits of a builder who hides them on their own page for it, listing them after the others" do
      ada = create(:user, username: "ada")
      2.times { create(:entry, user: ada, repo_name: "builder/side.app") }
      create(:github_repo, user: ada, full_name: "builder/side.app", name: "side.app", hidden_numbers: [ "commits" ])
      create(:entry, user: create(:user, username: "cy"), repo_name: "builder/side.app")

      get "/builder/side.app"

      rows = html.xpath("//h2[text()='Also building this']/following-sibling::ul[1]//a")
      expect(rows.map { |row| [ row.text.squish, row["href"] ] }).to eq([ [ "@cy 1 commit", "/cy/side.app" ], [ "@ada", "/ada/side.app" ] ])
    end
  end

  it "lays its first panel out as the landing's, its follow box under what it is, and heads its details with its picture" do
    user.github_repos.find_by(full_name: "builder/side.app").update!(image_edit: "https://side.example/cover.png")

    get "/builder/side.app"

    page = Nokogiri::HTML(response.body)
    header = page.at_css("section[aria-label='side.app']")
    expect(header["class"].split).to include("os-panel", "os-stage")
    expect(header.at_css(".os-stage-who h1").text.squish).to eq("side.app")
    expect(header.at_css(".os-stage-who .os-hero-try [data-subscribe-box]")).to be_present
    expect(header.at_css("[data-react='progress']")["class"]).to eq("os-stage-island")
    expect(header.css("img[src='https://side.example/cover.png']")).to be_empty
    picture = page.at_css("aside[aria-labelledby='details'] h2#details + img[src='https://side.example/cover.png']")
    expect(picture["data-controller"]).to eq("picture")
    expect(picture.key?("data-loading")).to be(true)
    expect(picture["class"]).to include("data-loading:animate-pulse")
  end

  it "shares the project's picture as the link's preview, its card without one" do
    preview = -> { Nokogiri::HTML(response.body).css("meta[property='og:image'], meta[name='twitter:image']").map { |meta| meta["content"] } }

    get "/builder/side.app"
    expect(preview.call).to eq([ "http://www.example.com/og/builder/side.app?v=#{SeoHelper::SHARE_CARD_VERSION}" ] * 2)

    user.github_repos.find_by(full_name: "builder/side.app").update!(image_edit: "https://side.example/cover.png")
    get "/builder/side.app"
    expect(preview.call).to eq([ "https://side.example/cover.png" ] * 2)
  end

  it "draws a project past the tenth in ink on its own page, with no dot by its name" do
    9.times { |i| 2.times { create(:entry, user: user, repo_name: "builder/p#{i}") } }

    get "/builder/side.app"

    page = Nokogiri::HTML(response.body)
    expect(page.at_css("h1 .os-dot")).to be_nil
    expect(page.css("svg path[data-number]").map { |path| path["class"] }.uniq).to eq([ "os-project-none fill-(--project)" ])
    expect(page.at_css("section[aria-label='side.app']")["class"].split).to include("os-project-none")
  end

  it "finds the project whatever the case of its name" do
    get "/builder/SIDE.APP"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(%(rel="canonical" href="http://www.example.com/builder/side.app"))
  end

  # A browser's Accept header ends in */*, so Rails reads the format from the
  # path's ending instead; a repo name can end in one it knows.
  describe "a project whose name ends in a file extension, asked for by a browser" do
    let(:chrome) { { "Accept" => "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" } }

    %w[deployment-next.js wilmake.csv].each do |name|
      it "renders /builder/#{name} as the whole page" do
        create(:github_repo, user: user, full_name: "builder/#{name}", name: name)
        create(:entry, user: user, repo_name: "builder/#{name}", title: "Work on #{name}")

        get "/builder/#{name}", headers: chrome

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/html")
        expect(response.body).to include("<html", "<title>", "Work on #{name}")
        expect(response.body).to include(%(rel="canonical" href="http://www.example.com/builder/#{name}"))
      end
    end
  end

  it "opens on another window from the pills, with no table under the chart" do
    get "/builder/side.app", params: { range: "30d" }

    page = Nokogiri::HTML(response.body)
    expect(page.at_css("[aria-label='Time range'][role='group'] a[aria-current='page']").text).to eq("30 days")
    expect(page.at_css("[data-react='progress'] svg[role='img']")["aria-label"]).to eq("Commits per day by project, last 30 days")
    expect(page.css("[data-react='progress'] .os-big, [data-chart-table]")).to be_empty
  end

  describe "a builder with more projects than colours" do
    before do
      10.times { |i| 3.times { create(:entry, user: user, repo_name: "builder/top#{i}", occurred_at: 1.day.ago) } }
      create(:entry, user: user, repo_name: "builder/fire", occurred_at: 9.days.ago)
    end

    def more_from
      Nokogiri::HTML(response.body).at_xpath("//h2[starts-with(text(), 'More from')]/following-sibling::ul[1]").css("a").map { |row| row.text.squish.split.first }
    end

    def more_link
      Nokogiri::HTML(response.body).at_xpath("//h2[starts-with(text(), 'More from')]/following-sibling::p[1]/a")
    end

    it "lists under More from the projects with a colour, and links the rest to the list on the builder's stage" do
      get "/builder/fire"

      expect(more_from).to eq((0..9).map { |i| "top#{i}" })
      expect([ more_link.text, more_link["href"] ]).to eq([ "and 2 more projects", "/builder#more-projects" ])
    end

    it "lists the other nine on a project with a colour's own page" do
      get "/builder/top0"

      expect(more_from).to eq((1..9).map { |i| "top#{i}" })
      expect(more_link.text).to eq("and 3 more projects")
    end
  end

  describe "a project the builder hid" do
    # As the dashboard's switch hides it: the repo, and its synced entries.
    before do
      user.github_repos.find_by(full_name: "builder/side.app").update!(included: false)
      user.entries.where(repo_name: "builder/side.app", source: "github").update_all(hidden: true)
    end

    it "is gone for visitors, with what was logged on it, from its page and the builder's" do
      get "/builder/side.app"
      expect(response).to redirect_to("/builder")

      get "/builder"
      expect(response.body).not_to include("side.app", "Launched it")
    end

    it "opens for the builder alone, as it would show, saying only they see it" do
      sign_in_as(user)
      get "/builder/side.app"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Only you can see this page", "Ship the form", "Launched it")
      expect(Nokogiri::HTML(response.body).at_css("a:contains('Show it again on the dashboard')")["href"]).to eq("/dashboard?row=#{user.github_repos.find_by!(name: "side.app").id}")
      expect(user.project_views.count).to eq(0)
    end

    it "answers the chart's other windows for the builder alone, and never into a shared cache" do
      params = { range: "30d", project: "builder/side.app", reveal: "builder/side.app" }
      get "/api/progress/builder", params: params
      expect(response.parsed_body["numbers"]).to eq([])
      expect(response.headers["Cache-Control"]).to include("private")

      sign_in_as(user)
      get "/api/progress/builder", params: params
      expect(response.parsed_body["numbers"].map { |number| number["value"] }).to eq([ "1" ])
      expect(response.headers["Cache-Control"]).to include("private")
    end
  end

  it "sends a name that is no project back to the builder's page" do
    get "/builder/nope"

    expect(response).to redirect_to("/builder")
  end

  it "answers 404 for a builder who does not exist, on the site's 404 page" do
    get "/nobody/side.app"

    expect(response).to have_http_status(:not_found)
    expect(Nokogiri::HTML(response.body).at_css("h1").text).to eq("This page doesn't exist")
  end

  describe "visits" do
    let(:browser) { { "HTTP_USER_AGENT" => "Mozilla/5.0 (Macintosh) Safari/605.1.15", "HTTP_REFERER" => "https://news.ycombinator.com/item?id=1" } }

    def view_ticket_in(body)
      Nokogiri::HTML(body).at_css("[data-controller='page-view']")&.[]("data-page-view-ticket-value")
    end

    it "counts a visitor's once the page sends it back, by the project's repo, with where they came from" do
      expect { get "/builder/side.app", headers: browser }.not_to change(user.project_views, :count)
      expect { post "/pv", params: { t: view_ticket_in(response.body) }, headers: browser }.to change(user.project_views, :count).by(1)

      expect(user.project_views.last).to have_attributes(repo_name: "builder/side.app", referrer: "news.ycombinator.com")
      expect(user.profile_views.count).to eq(0)
    end

    it "keeps the visitor's address hashed with the day and a key, as the builder's page does" do
      get "/builder/side.app", headers: browser
      post "/pv", params: { t: view_ticket_in(response.body) }, headers: browser.merge("REMOTE_ADDR" => "203.0.113.7")

      expect(user.project_views.last.ip_hash).to eq(VisitorHash.of("203.0.113.7"))
      expect(user.project_views.last.ip_hash).not_to eq(Digest::SHA256.hexdigest("203.0.113.7#{Date.current}"))
    end

    it "never counts the builder's own visit" do
      sign_in_as(user)
      get "/builder/side.app", headers: browser

      expect(view_ticket_in(response.body)).to be_nil
    end

    it "never counts a bot's visit" do
      get "/builder/side.app", headers: { "HTTP_USER_AGENT" => "Googlebot/2.1 (+http://www.google.com/bot.html)" }

      expect(view_ticket_in(response.body)).to be_nil
    end
  end

  describe "site visits" do
    let(:repo) { user.github_repos.find_by!(name: "side.app") }

    before do
      repo.update!(site_source: "script", site_token: "os_a", site_set_up_at: 3.days.ago, site_first_visit_at: 3.days.ago)
      repo.site_visit_days.create!(day: Date.current, visits: 1204, visitors: 800)
      user.update!(pro: true)
    end

    # A pill's name, then its name on a phone after a slash where it has one.
    def named(pill)
      names = pill.css("span").map(&:text)
      names.any? ? names.join(" / ") : pill.text.squish
    end

    # The pills at the top right, by name, each with whether its number is
    # the one read out; a page with one number has none.
    def pills
      Nokogiri::HTML(response.body).css(".os-stage-read [aria-label='Numbers on the chart'] a").map { |pill| [ named(pill), pill["aria-current"] == "true" ] }
    end

    # The number read out big at the top right, and what it counts.
    def readout
      Nokogiri::HTML(response.body).css(".os-stage-read .os-hero-big, .os-stage-read .os-hero-what").map(&:text)
    end

    # The chart script's first view (ProgressViewSerializer), from the JSON
    # beside the chart.
    def view
      JSON.parse(Nokogiri::HTML(response.body).at_css("#progress-props").text)["initial"]
    end

    def drawn
      Nokogiri::HTML(response.body).css("svg[role='img'] path[data-number]").map { |path| path["data-number"] }
    end

    it "reads site visits out at the top right with a pill per number, over its commits in bars, the chart comparing them" do
      get "/builder/side.app"
      expect(pills).to eq([ [ "Commits", false ], [ "Site visits / Visits", true ] ])
      expect(readout).to eq([ "1,204", "site visits, last 30 days" ])
      expect(drawn).to contain_exactly("commits", "visits")
      expect(Nokogiri::HTML(response.body).css(".os-chart.stage .os-gridline, .os-chart.stage .os-ylab")).to be_empty
      expect(Nokogiri::HTML(response.body).css(".os-chart ~ .os-note")).to be_empty

      get "/builder/side.app", params: { show: "visits", range: "30d" }
      page = Nokogiri::HTML(response.body)
      expect(pills).to eq([ [ "Commits", false ], [ "Site visits / Visits", true ] ])
      expect(drawn).to eq([ "visits" ])
      expect(page.css(".os-big")).to be_empty
      expect(page.css(".os-chart ~ .os-note")).to be_empty
      props = JSON.parse(page.at_css("#progress-props").text)
      expect(props).to include("mode" => "project", "endpoint" => "/api/progress/builder?project=builder%2Fside.app")
      expect(props["initial"]).to include("drawn" => [ "visits" ], "defaultShow" => %w[commits visits])
    end

    it "lets the builder hide its commits from visitors, which leaves site visits alone on the chart" do
      repo.update!(hidden_numbers: [ "commits" ])
      get "/builder/side.app"

      expect(pills).to be_empty
      expect(readout).to eq([ "1,204", "site visits, last 30 days" ])
      expect(drawn).to eq([ "visits" ])
    end

    it "keeps them off the page while switched off, or while Free counts the project set up first" do
      repo.update!(hidden_numbers: %w[visits site_visitors])
      get "/builder/side.app"
      expect(pills).to be_empty
      expect(readout).to eq([ "1", "commit, last 30 days" ])

      repo.update!(hidden_numbers: [])
      user.update!(pro: false)
      get "/builder/side.app"
      expect(pills).to eq([ [ "Commits", false ], [ "Site visits / Visits", true ] ])

      first = create(:github_repo, user: user, homepage: "https://first.example", site_source: "script", site_set_up_at: 10.days.ago)
      get "/builder/side.app"
      expect(pills).to be_empty
      expect(readout).to eq([ "1", "commit, last 30 days" ])
      expect(response.body).not_to include("1,204", "Site visitors")

      first.destroy!
      get "/builder/side.app"
      expect(pills).to eq([ [ "Commits", false ], [ "Site visits / Visits", true ] ])
    end

    it "keeps site visitors off the page until the first visit, as it keeps site visits" do
      repo.update!(site_first_visit_at: nil)
      get "/builder/side.app"

      expect(pills).to be_empty
      expect(readout).to eq([ "1", "commit, last 30 days" ])
      expect(response.body).not_to include("Site visitors")
    end

    it "shows site visitors to everyone by default in the tooltip beside site visits, never as a line even when asked, and drops them while the builder switches them off" do
      get "/builder/side.app", params: { show: "site_visitors", range: "30d" }
      expect(pills).to eq([ [ "Commits", false ], [ "Site visits / Visits", true ] ])
      expect(drawn).to contain_exactly("commits", "visits")
      expect(view["chart"]["tips"]).to eq([ { "key" => "commits", "label" => "Commits", "line" => true }, { "key" => "visits", "label" => "Site visits", "line" => true },
                                            { "key" => "site_visitors", "label" => "Site visitors", "line" => false } ])
      expect(view["chart"]["columns"].last["rows"].sole["values"]).to eq(%w[1 172.0 114.3])

      sign_in_as(user)
      patch "/projects/#{repo.id}/numbers", params: { number: "site_visitors", shown: "false", back: "project" }
      delete sign_out_path
      get "/builder/side.app", params: { show: "site_visitors" }
      expect(pills).to eq([ [ "Commits", false ], [ "Site visits / Visits", true ] ])
      expect(view["chart"]["tips"].pluck("key")).to eq(%w[commits visits])
      expect(response.body).not_to include("Site visitors", "site_visitors")
      get "/builder"
      expect(Nokogiri::HTML(response.body).at_css("[data-chart-row='builder/side.app']").css("td").map { |cell| cell.text.squish })
        .to eq([ "Commits 1", "Site visits 1,204" ])

      sign_in_as(user)
      patch "/projects/#{repo.id}/numbers", params: { number: "site_visitors", shown: "true", back: "project" }
      delete sign_out_path
      get "/builder/side.app"
      expect(view["chart"]["tips"].pluck("key")).to eq(%w[commits visits site_visitors])
    end

    it "draws the page's own numbers for a link that asks for site visitors alone" do
      get "/builder/side.app", params: { show: "site_visitors" }

      expect(view).to include("drawn" => %w[commits visits], "defaultShow" => %w[commits visits])
      expect(drawn).to contain_exactly("commits", "visits")
      expect(view["numbers"].pluck("key")).to eq(%w[commits visits])
    end

    it "shows them on the builder's page too, over every project's commits" do
      get "/builder"

      page = Nokogiri::HTML(response.body)
      expect(pills).to eq([ [ "Commits", false ], [ "Site visits / Visits", true ] ])
      expect(readout).to eq([ "1,204", "site visits, last 30 days" ])
      expect(page.css("svg[role='img'] path[data-number]").map { |path| path["data-number"] }.uniq).to eq(%w[commits visits])
      expect(page.css("svg[role='img'] path[data-number='commits']").map { |path| path["style"] }.uniq).to eq([ "opacity: 0.42" ])
      expect(page.css(".os-chart.stage .os-gridline, .os-chart.stage .os-ylab")).to be_empty
      expect(page.css(".os-end.pulse")).to be_present
      row = Nokogiri::HTML(response.body).at_css("[data-chart-row='builder/side.app']")
      expect(row.css("td").map { |cell| cell.text.squish }).to eq([ "Commits 1", "Site visits 1,204", "Site visitors 800" ])
    end

    it "shows no number of projects that hide their commits and site visits, their site visitors with them, in the table or the chart" do
      other = create(:github_repo, user: user, full_name: "builder/other", name: "other", homepage: "https://other.example", site_source: "script", site_token: "os_b",
                                   site_set_up_at: 3.days.ago, site_first_visit_at: 3.days.ago)
      other.site_visit_days.create!(day: Date.current, visits: 30, visitors: 21)
      [ repo, other ].each { |each| each.update!(hidden_numbers: %w[commits visits]) }

      get "/builder"
      page = Nokogiri::HTML(response.body)
      expect(page.css("[data-chart-row]").to_h { |row| [ row["data-chart-row"], row.css("td").map { |cell| cell.text.squish } ] })
        .to eq("builder/side.app" => [], "builder/other" => [])
      expect([ view["drawn"], view["chart"]["note"], page.at_css(".os-chart ~ .os-note") ]).to eq([ [], nil, nil ])
      expect(page.css("svg[role='img']")).to be_empty
      expect(response.body).not_to include("Site visitors", "site_visitors")
    end

    it "keeps a project's site visitors off the stage, the tooltip, the script's view and its own page while it hides its site visits, whatever their own switch says" do
      other = create(:github_repo, user: user, full_name: "builder/other", name: "other", homepage: "https://other.example", site_source: "script", site_token: "os_b",
                                   site_set_up_at: 50.days.ago, site_first_visit_at: 40.days.ago, hidden_numbers: [ "visits" ])
      other.site_visit_days.create!(day: Date.current, visits: 12_000, visitors: 9_999)
      other.site_visit_days.create!(day: 40.days.ago.to_date, visits: 3, visitors: 2)
      # Its site visitors as the table, the toggles or the tooltip would write them.
      hidden = [ "9,999", "9999", "1428.4" ]
      tooltip = ->(chart) { chart["columns"].last["rows"].to_h { |row| [ row["name"], row["values"] ] } }
      cells = ->(table) { table["rows"].to_h { |row| [ row["name"], row["cells"].to_h { |cell| [ cell["key"], cell["value"] ] } ] } }

      get "/builder"
      expect(Nokogiri::HTML(response.body).css("[data-chart-row]").to_h { |row| [ row["data-chart-row"], row.css("td").map { |cell| cell.text.squish } ] })
        .to eq("builder/side.app" => [ "Commits 1", "Site visits 1,204", "Site visitors 800" ], "builder/other" => [ "Commits 1", "Site visits –", "Site visitors –" ])
      expect([ cells.call(view["table"])["other"], tooltip.call(view["chart"]) ])
        .to eq([ { "commits" => "1", "visits" => nil, "site_visitors" => nil }, { "side.app" => %w[1 172.0 114.3], "other" => %w[1 – –] } ])
      expect(response.body).not_to include(*hidden)

      get "/api/progress/builder"
      expect([ cells.call(response.parsed_body["table"])["other"], tooltip.call(response.parsed_body["chart"])["other"] ])
        .to eq([ { "commits" => "1", "visits" => nil, "site_visitors" => nil }, %w[1 – –] ])
      expect(response.body).not_to include(*hidden)

      # Its calendar starts at what its page shows, never at its first site visitor.
      get "/builder/other"
      expect(view["calendar"]["earliest"]).to eq(Date.current.iso8601)
      expect(response.body).not_to include(*hidden, "site_visitors", 40.days.ago.to_date.iso8601)
      get "/api/progress/builder", params: { project: "builder/other" }
      expect(response.parsed_body["calendar"]["earliest"]).to eq(Date.current.iso8601)
      expect(response.body).not_to include(*hidden, "site_visitors")

      other.update!(hidden_numbers: [])
      get "/builder"
      expect([ cells.call(view["table"])["other"], tooltip.call(view["chart"])["other"] ])
        .to eq([ { "commits" => "1", "visits" => "12,000", "site_visitors" => "9,999" }, %w[1 1714.3 1428.4] ])
      get "/builder/other"
      expect(view["calendar"]["earliest"]).to eq(40.days.ago.to_date.iso8601)
    end

    it "never puts the site visitors of a project that hides them in the page or the script's view, its tooltip saying a dash" do
      other = create(:github_repo, user: user, full_name: "builder/other", name: "other", homepage: "https://other.example", site_source: "script", site_token: "os_b",
                                   site_set_up_at: 3.days.ago, site_first_visit_at: 3.days.ago, hidden_numbers: [ "site_visitors" ])
      other.site_visit_days.create!(day: Date.current, visits: 12_000, visitors: 9_999)
      # Its site visitors as the table, the toggles or the tooltip would write them.
      hidden = [ "9,999", "9999", "1428.4" ]
      tooltip = ->(chart) { chart["columns"].last["rows"].to_h { |row| [ row["name"], row["values"] ] } }

      get "/builder"
      expect(view["chart"]["tips"].pluck("key")).to eq(%w[commits visits site_visitors])
      expect(tooltip.call(view["chart"])).to eq("side.app" => %w[1 172.0 114.3], "other" => %w[1 1714.3 –])
      expect(response.body).not_to include(*hidden)

      get "/api/progress/builder"
      expect(tooltip.call(response.parsed_body["chart"])).to eq("side.app" => %w[1 172.0 114.3], "other" => %w[1 1714.3 –])
      expect(response.body).not_to include(*hidden)

      get "/builder/other"
      expect(view["chart"]["tips"].pluck("key")).to eq(%w[commits visits])
      expect(response.body).not_to include(*hidden, "site_visitors")
    end
  end

  it "is linked from the builder's page and listed in the sitemap" do
    create_list(:entry, 9, user: user, repo_name: "builder/side.app")

    get "/builder"
    expect(response.body).to include(%(href="/builder/side.app"))

    get "/sitemap.xml"
    expect(response.body).to include("http://www.example.com/builder/side.app")
  end

  it "stays out of search until the project has enough commits" do
    get "/builder/side.app"
    expect(response.body).to include(%(<meta name="robots" content="noindex">))

    create_list(:entry, 9, user: user, repo_name: "builder/side.app")
    get "/builder/side.app"
    expect(response.body).not_to include(%(name="robots"))
  end
end
