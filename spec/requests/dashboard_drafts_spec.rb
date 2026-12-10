require "rails_helper"
require "support/env_helper"

# The entry box's Draft an entry, and a draft in the box (DRAFTED_POSTS_BUILD.md).
RSpec.describe "Dashboard, drafted posts", type: :request do
  let(:user) { create(:user, username: "nora") }
  let(:shipnote) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote") }
  let(:quietmail) { create(:github_repo, user: user, name: "quietmail", full_name: "nora/quietmail") }

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }
  # Open to every builder, as at launch (PostDraft::OPEN).
  before { stub_const("PostDraft::OPEN", true) }

  before do
    create_list(:entry, 16, user: user, repo_name: shipnote.full_name, occurred_at: 1.day.ago)
    create_list(:entry, 3, user: user, repo_name: quietmail.full_name, occurred_at: 2.days.ago)
    sign_in_as(user)
  end

  def page
    get "/dashboard", params: @params
    Nokogiri::HTML(response.body)
  end

  # Draft an entry beside Post entry, where the box folds to its line and in its send row.
  def places(html)
    html.css("form.dt-form > .dt-shut.dt-acts, form.dt-form .dt-send > .dt-acts")
  end

  # What a button in the box says: a menu by its summary.
  def label(part)
    return part["value"] if part.name == "input"

    (part.name == "details" ? part.at_css("summary") : part).text.squish
  end

  it "offers the projects before Post entry, folded and open, busiest first, each a button that puts its commits into features" do
    html = page

    expect(html.at_css(".dt-box-head > .dt-week")).to be_present
    ask = html.at_css("form#draft-ask[hidden]")
    expect([ ask["action"], ask["method"] ]).to eq([ "/post_drafts", "post" ])
    expect(html.at_css("form#draft-features[hidden]")["action"]).to eq("/post_drafts/features")
    expect(places(html).size).to eq(2)
    expect(places(html).map { |acts| acts.element_children.map { |part| label(part) } })
      .to eq([ [ "Draft an entry", "Post entry" ], [ "Draft an entry", "Post to X", "Post entry" ] ])
    places(html).each do |acts|
      menu = acts.at_css("details.dt-draft:not(.dt-xask)")
      expect([ menu["data-controller"], menu["open"], menu.at_css("summary")["class"] ]).to eq([ "dropdown", nil, "os-btn2" ])
      rows = menu.css(".dt-draft-list button")
      expect(rows.map { |row| [ row["type"], row["form"], row["name"], row["value"], row.text.squish ] })
        .to eq([ [ "submit", "draft-features", "github_repo_id", shipnote.id.to_s, "shipnote16 commits" ],
                 [ "submit", "draft-features", "github_repo_id", quietmail.id.to_s, "quietmail3 commits" ] ])
      expect([ rows.first["aria-label"], rows.first["data-turbo-submits-with"] ]).to eq([ "Draft an entry about shipnote, from 16 commits", "Reading…" ])
      expect(rows.map { |row| row["data-turbo-frame"] }.uniq).to eq([ acts.at_css("turbo-frame")["id"] ])
    end
    expect(places(html).map { |acts| acts.at_css("details > turbo-frame")["id"] }).to eq(%w[draft-menu-shut draft-menu-open])
    expect(html.css(".dt-feats")).to be_empty
  end

  it "counts a posted draft in the week as an update, not as one more commit" do
    create(:entry, user: user, source: "manual", entry_type: "shipped", repo_name: shipnote.full_name, title: "Scheduled notes are out.",
                   occurred_at: 1.hour.ago)

    expect(page.at_css(".dt-box-head > .dt-week").text.squish).to include("You shipped 19 commits across 2 repos. You logged 1 update.")
  end

  it "keeps Post entry the entry form's first button, so Enter in its line posts the entry" do
    own = page.at_css("form.dt-form").css("button, input[type='submit']").reject { |button| button["form"] }

    expect(own.first["value"]).to eq("Post entry")
    expect(page.css("form.dt-form form")).to be_empty
  end

  it "shows the box as today without a key" do
    with_env("ANTHROPIC_API_KEY" => "") do
      html = page
      expect(html.css(".dt-draft:not(.dt-xask), .dt-shut.dt-acts, #draft-ask")).to be_empty
      expect([ html.at_css(".dt-box-head > .dt-week"), html.at_css("form.dt-form > input.os-btn.dt-shut") ]).to all(be_present)
      expect(places(html).map { |acts| acts.element_children.map { |part| label(part) } }).to eq([ [ "Post to X", "Post entry" ] ])
    end
  end

  it "shows the box as today with nothing to offer" do
    Entry.update_all(landed_at: 8.days.ago)

    html = page
    expect(html.css(".dt-draft:not(.dt-xask), .dt-shut.dt-acts, #draft-ask, #draft-features")).to be_empty
    expect(places(html).map { |acts| acts.element_children.map { |part| label(part) } }).to eq([ [ "Post to X", "Post entry" ] ])
  end

  it "says no drafts are left today in the button's place, not as a button" do
    create_list(:post_draft, 3, user: user, github_repo: shipnote)
    html = page

    expect(html.css(".dt-box details:not(.dt-xask), #draft-ask, #draft-features, [form='draft-ask']")).to be_empty
    expect(places(html).map { |acts| acts.at_css("span.os-btn2[aria-disabled='true']").text }).to eq([ "No drafts left today" ] * 2)
  end

  describe "a project's features to pick (?features=)" do
    let(:commits) { Entry.where(repo_name: shipnote.full_name).order(:id).to_a }
    let!(:grouping) do
      commits.last(4).each_with_index { |commit, index| commit.update!(landed_at: (10 - index).minutes.ago) }
      create(:post_draft_grouping, user: user, github_repo: shipnote, commit_ids: commits.map(&:id),
                                   features: [ { "name" => "Scheduled notes", "ids" => commits.first(12).map(&:id) + [ commits[15].id ] },
                                               { "name" => "Maintenance", "ids" => commits[12..13].map(&:id) },
                                               { "name" => "Note previews", "ids" => [ commits[14].id ] } ])
    end

    before { @params = { features: shipnote.id } }

    def frame(id, params = @params)
      get "/dashboard", params: params, headers: { "Turbo-Frame" => id }
      Nokogiri::HTML(response.body)
    end

    it "opens the folded line's menu on them by address: the row clicked heads them, then a tick box a feature, the one landed last first, and Draft from" do
      create(:post_draft, user: user, github_repo: shipnote, entry: create(:entry, user: user, source: "manual"), commit_ids: [ commits[14].id ])
      html = page

      expect(html.at_css(".dt-box[data-controller='composer']")["data-composer-held-value"]).to be_nil
      list = html.at_css("form.dt-form > .dt-shut details.dt-draft[open] > turbo-frame#draft-menu-shut > .dt-feats")
      head = list.at_css("a.dt-feats-head")
      expect([ head.text.squish, head["href"], head["data-turbo-frame"], head["aria-label"] ]).to eq([ "shipnote16 commits", "/dashboard", "draft-menu-shut", "Back to the projects" ])
      expect(list.at_css(".dt-feats-label").text).to eq("What the post is about")
      expect(list.css("label.dt-feat").map { |row| [ row.at_css("input")["value"], row.text.squish ] })
        .to eq([ [ "0", "Scheduled notes13 commits" ], [ "2", "Note previewsPosted" ], [ "1", "Maintenance2 commits" ] ])
      expect(list.css("label.dt-feat input").map { |box| [ box["type"], box["form"], box["name"], box["checked"] ] }).to all(eq([ "checkbox", "draft-ask", "features[]", nil ]))
      expect(list.at_css("input[type='hidden'][form='draft-ask'][name='grouping_id']")["value"]).to eq(grouping.id.to_s)
      go = list.at_css("button.dt-feats-go")
      expect([ go.text, go["form"], go["name"], go["value"], go["data-turbo-frame"], go["data-turbo-submits-with"] ])
        .to eq([ "Draft from 0 features", "draft-ask", "github_repo_id", shipnote.id.to_s, "_top", "Drafting…" ])
      expect(html.css("form.dt-form .dt-send .dt-feats, form.dt-form .dt-send details[open]")).to be_empty
    end

    it "draws the menu's list alone for its frame: the features of ?features=, else the projects" do
      list = frame("draft-menu-open")

      expect(list.at_css("turbo-frame#draft-menu-open > .dt-feats a.dt-feats-head")["data-turbo-frame"]).to eq("draft-menu-open")
      expect(list.css(".dt-box, form.dt-form")).to be_empty
      expect(frame("draft-menu-shut", {}).css("turbo-frame#draft-menu-shut > .dt-draft-list[role='menu'] button").map { |row| row.text.squish })
        .to eq([ "shipnote16 commits", "quietmail3 commits" ])
    end

    it "shows a refusal from the ask over the projects, in the menu" do
      stub_request(:post, "https://api.anthropic.com/v1/messages").to_timeout
      post post_drafts_features_path, params: { github_repo_id: quietmail.id }, headers: { "Turbo-Frame" => "draft-menu-shut" }
      follow_redirect!(headers: { "Turbo-Frame" => "draft-menu-shut" })

      list = Nokogiri::HTML(response.body)
      expect(list.at_css("turbo-frame#draft-menu-shut .dt-draft-alert[role='alert']").text).to eq("The draft did not arrive. Try again in a minute.")
      expect(list.css(".dt-draft-list button").size).to eq(2)
    end

    it "ticks a project's one feature for the builder" do
      grouping.update!(features: [ { "name" => "Scheduled notes", "ids" => commits.map(&:id) } ])
      list = page.at_css(".dt-feats")

      expect(list.at_css("label.dt-feat input")["checked"]).to be_present
      expect(list.at_css("button.dt-feats-go").text).to eq("Draft from 1 feature")
    end

    it "shows the projects when the project's commits changed since, or the project is not offered or not the builder's" do
      [ -> { create(:entry, user: user, repo_name: shipnote.full_name, occurred_at: 1.minute.ago) },
        -> { @params = { features: create(:github_repo).id } },
        -> { @params = { features: "x" } } ].each do |change|
        change.call
        html = page

        expect(html.css(".dt-feats, details[open]")).to be_empty
        expect(html.css(".dt-draft-list button[form='draft-features']")).to be_present
      end
    end
  end

  describe "a draft in the box" do
    let(:grouping) { create(:post_draft_grouping, user: user, github_repo: shipnote) }
    let(:draft) do
      create(:post_draft, user: user, github_repo: shipnote, commits_count: 16, text: "In shipnote you can now schedule a note.", post_draft_grouping: grouping, picked: [ 0, 2 ])
    end

    before { @params = { draft: draft.id } }

    it "keeps the week in the head; says under the post that AI wrote it, from what, with Clear and Draft again before Post entry" do
      html = page
      expect(html.at_css(".dt-box[data-controller='composer']")["data-composer-held-value"]).to eq("true")
      expect(html.at_css(".dt-box-head > .dt-week .t").text).to eq("This week")

      form = html.at_css("form.dt-form.draft.open")
      expect(form["action"]).to eq("/post_drafts/#{draft.id}/entry")
      expect(form.css("input[name='entry[title]'], textarea[name='entry[body]'], .dt-line, .dt-shut")).to be_empty
      post = form.at_css("textarea.dt-area[name='entry[post]']")
      expect([ post.text.strip, post["placeholder"], post["aria-label"] ]).to eq([ "In shipnote you can now schedule a note.", "Your post", "Your post" ])
      expect(form.at_css("input[name='entry[entry_type]'][checked]")["value"]).to eq("shipped")
      expect(form.at_css("input[name='entry[repo_name]']")["value"]).to eq("nora/shipnote")
      expect(form.at_css(".dt-send > .dt-week").text.squish)
        .to eq("Draft AI wrote this from 16 commits to shipnote. Read it before it goes out under your name.")
      expect(form.css(".dt-send .dt-acts > *").map { |button| [ button["class"], label(button) ] })
        .to eq([ [ "os-btn2", "Clear" ], [ "os-btn2", "Draft again" ], [ "os-btn2", "Post entry" ], [ "dt-draft dt-xask", "Post to X" ] ])
      expect(form.at_css(".dt-acts a")["href"]).to eq("/dashboard")
      again = form.at_css("button[form='draft-ask']")
      expect([ again["name"], again["value"], again["data-turbo-submits-with"] ]).to eq([ "github_repo_id", shipnote.id.to_s, "Drafting…" ])
      expect(form.css("input[type='hidden'][form='draft-ask']").map { |input| [ input["name"], input["value"] ] })
        .to eq([ [ "features[]", "0" ], [ "features[]", "2" ], [ "grouping_id", grouping.id.to_s ] ])
      expect(html.at_css("form#draft-ask[hidden]")["action"]).to eq("/post_drafts")
      expect(form.css("form")).to be_empty
    end

    it "asks for the X username under Post to X when Openstage has none, the field off until the ask opens" do
      ask = page.at_css("form.dt-form.draft details.dt-xask")

      expect([ ask["data-controller"], ask["data-action"], ask.at_css("summary")["class"] ]).to eq([ "dropdown x-name", "toggle->x-name#toggle", "os-btn" ])
      field = ask.at_css("input[name='x_username']")
      expect([ ask.at_css("label[for='x_username']").text, field["placeholder"], field["required"], field["disabled"] ])
        .to eq([ "X username", "@", "required", "disabled" ])
      to_x = ask.at_css("button[name='to_x']")
      expect([ to_x.text, to_x["class"], to_x["formtarget"], to_x["data-turbo"], to_x["data-action"] ])
        .to eq([ "Post to X", "os-btn", "_blank", "false", "composer#sent x-name#sent" ])
    end

    it "asks for no X username when Openstage has one: Post to X goes at once" do
      user.update!(x_username: "nora_ships")
      form = page.at_css("form.dt-form.draft")

      expect(form.css("input[name='x_username'], details.dt-xask")).to be_empty
      to_x = form.at_css(".dt-acts > button[name='to_x']")
      expect([ to_x.text, to_x["class"], to_x["formtarget"], to_x["data-turbo"], to_x["data-action"] ]).to eq([ "Post to X", "os-btn", "_blank", "false", "composer#sent" ])
    end

    context "sent to X" do
      before do
        user.update!(x_username: "nora_ships")
        create(:x_send, user: user, post_draft: draft, sent_at: 2.minutes.ago,
                        fields: { "entry_type" => "released", "post" => "Shipnote notes can be scheduled now.", "url" => "https://shipnote.app",
                                  "repo_name" => "", "occurred_at" => "2026-12-10T14:02" })
      end

      it "keeps the box as it was sent, and says it looks for the post on X, the page coming again meanwhile" do
        form = page.at_css("form.dt-form.draft.open")

        expect(form.at_css("textarea[name='entry[post]']").text.strip).to eq("Shipnote notes can be scheduled now.")
        expect(form.at_css("input[name='entry[entry_type]'][checked]")["value"]).to eq("released")
        expect(form.at_css("input[name='entry[url]']")["value"]).to eq("https://shipnote.app")
        expect(form.at_css("input[name='entry[repo_name]']")["value"]).to eq("")
        expect(form.at_css("input[name='entry[occurred_at]']")["value"]).to eq("2026-12-10T14:02")
        wait = form.at_css(".dt-send > .dt-week [data-x-wait]")
        expect([ wait.text, wait["data-controller"] ]).to eq([ "Looking for your post on X. Once it's there, the entry goes on your stage.", "reload" ])
        expect(form.css(".dt-acts > *").map { |button| label(button) }).to include("Post entry", "Post to X")
      end

      it "says the post was not found once its time on X is over, and comes again no more" do
        draft.x_send.update!(sent_at: 16.minutes.ago)
        form = page.at_css("form.dt-form.draft.open")

        expect(form.at_css(".dt-send > .dt-week [data-x-missed]").text).to eq("Your post wasn't found on X. Post entry puts it on your stage.")
        expect(form.css("[data-controller='reload']")).to be_empty
      end
    end

    it "is not offered again while it waits in the box" do
      expect(page.css(".dt-draft:not(.dt-xask)")).to be_empty
    end

    it "has no Draft again when it was drafted before features were picked" do
      draft.update!(post_draft_grouping: nil, picked: [])

      expect(page.css("form.dt-form.draft [form='draft-ask']")).to be_empty
    end

    it "ignores a draft of another builder, a declined one and a posted one" do
      [ create(:post_draft, github_repo: create(:github_repo)), create(:post_draft, user: user, github_repo: shipnote, status: "declined"),
        create(:post_draft, user: user, github_repo: shipnote, entry: create(:entry, user: user, source: "manual")) ].each do |other|
        @params = { draft: other.id }
        html = page

        expect(html.css("form.dt-form.draft, [data-composer-held-value]")).to be_empty
        expect(html.at_css("form.dt-form[action='/entries'] .dt-line")).to be_present
      end
    end

    it "ignores ?draft= without a key" do
      with_env("ANTHROPIC_API_KEY" => nil) { expect(page.css("form.dt-form.draft")).to be_empty }
    end
  end
end
