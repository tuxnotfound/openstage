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

  it "offers the projects before Post entry, folded and open, busiest first, each a button that puts its commits into features" do
    html = page

    expect(html.at_css(".dt-box-head > .dt-week")).to be_present
    ask = html.at_css("form#draft-ask[hidden]")
    expect([ ask["action"], ask["method"] ]).to eq([ "/post_drafts", "post" ])
    expect(html.at_css("form#draft-features[hidden]")["action"]).to eq("/post_drafts/features")
    expect(places(html).size).to eq(2)
    places(html).each do |acts|
      expect(acts.element_children.map { |part| part.name == "input" ? part["value"] : part.at_css("summary.os-btn2").text.squish })
        .to eq([ "Draft an entry", "Post entry" ])
      expect(acts.at_css("details.dt-draft:not([open])")["data-controller"]).to eq("dropdown")
      rows = acts.css(".dt-draft-list button")
      expect(rows.map { |row| [ row["type"], row["form"], row["name"], row["value"], row.text.squish ] })
        .to eq([ [ "submit", "draft-features", "github_repo_id", shipnote.id.to_s, "shipnote16 commits" ],
                 [ "submit", "draft-features", "github_repo_id", quietmail.id.to_s, "quietmail3 commits" ] ])
      expect([ rows.first["aria-label"], rows.first["data-turbo-submits-with"] ]).to eq([ "Draft an entry about shipnote, from 16 commits", "Reading…" ])
    end
    expect(html.css(".dt-features")).to be_empty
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
      expect(html.css(".dt-draft, .dt-acts, #draft-ask")).to be_empty
      expect([ html.at_css(".dt-box-head > .dt-week"), html.at_css("form.dt-form > input.os-btn.dt-shut") ]).to all(be_present)
    end
  end

  it "shows the box as today with nothing to offer" do
    Entry.update_all(landed_at: 8.days.ago)

    expect(page.css(".dt-draft, .dt-acts, #draft-ask, #draft-features")).to be_empty
  end

  it "says no drafts are left today in the button's place, not as a button" do
    create_list(:post_draft, 3, user: user, github_repo: shipnote)
    html = page

    expect(html.css(".dt-box details, #draft-ask, #draft-features, [form='draft-ask']")).to be_empty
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

    it "puts them in the box where the entry form was, held open: a chip a feature, the one landed last first, then the draft's row" do
      create(:post_draft, user: user, github_repo: shipnote, entry: create(:entry, user: user, source: "manual"), commit_ids: [ commits[14].id ])
      html = page

      expect(html.at_css(".dt-box[data-controller='composer']")["data-composer-held-value"]).to eq("true")
      expect(html.css(".dt-box .dt-line, .dt-box details.dt-draft, form.dt-form[action='/entries']")).to be_empty
      form = html.at_css("form.dt-form.dt-features.open")
      expect([ form["action"], form["method"], form["data-controller"], form["data-composer-target"] ]).to eq([ "/post_drafts", "post", "draft-pick", "form" ])
      expect(form.css("input[type='hidden']").to_h { |input| [ input["name"], input["value"] ] })
        .to include("github_repo_id" => shipnote.id.to_s, "grouping_id" => grouping.id.to_s)
      chips = form.css(".dt-chips[role='group'] label")
      expect(chips.map { |chip| [ chip.at_css("input")["value"], chip.at_css(".os-chip").text.squish ] })
        .to eq([ [ "0", "Scheduled notes13 commits" ], [ "2", "Note previewsPosted" ], [ "1", "Maintenance2 commits" ] ])
      expect(form.css(".dt-chips input").map { |box| [ box["type"], box["name"], box["checked"] ] }).to all(eq([ "checkbox", "features[]", nil ]))
      expect(form.at_css(".dt-send > .dt-week").text.squish).to eq("Draft shipnote, last 7 days")
      acts = form.css(".dt-send .dt-acts > *")
      expect(acts.map { |part| [ part.name, part["class"], part.text ] }).to eq([ [ "a", "os-btn2", "Clear" ], [ "button", "os-btn", "Draft from 0 features" ] ])
      expect([ acts.first["href"], acts.last["type"], acts.last["data-turbo-submits-with"] ]).to eq([ "/dashboard", "submit", "Drafting…" ])
    end

    it "picks a project's one feature for the builder" do
      grouping.update!(features: [ { "name" => "Scheduled notes", "ids" => commits.map(&:id) } ])
      form = page.at_css("form.dt-features")

      expect(form.at_css(".dt-chips input")["checked"]).to be_present
      expect(form.at_css("button.os-btn").text).to eq("Draft from 1 feature")
    end

    it "shows the box as before when the project's commits changed since, or the project is not offered or not the builder's" do
      [ -> { create(:entry, user: user, repo_name: shipnote.full_name, occurred_at: 1.minute.ago) },
        -> { @params = { features: create(:github_repo).id } },
        -> { @params = { features: "x" } } ].each do |change|
        change.call
        html = page

        expect(html.css(".dt-features, details[open]")).to be_empty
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
      expect(form.css(".dt-send .dt-acts > *").map { |button| [ button["class"], button.name == "input" ? button["value"] : button.text ] })
        .to eq([ [ "os-btn2", "Clear" ], [ "os-btn2", "Draft again" ], [ "os-btn2", "Post entry" ], [ "os-btn", "Post to X" ] ])
      expect(form.at_css(".dt-acts a")["href"]).to eq("/dashboard")
      again = form.at_css("button[form='draft-ask']")
      expect([ again["name"], again["value"], again["data-turbo-submits-with"] ]).to eq([ "github_repo_id", shipnote.id.to_s, "Drafting…" ])
      expect(form.css("input[type='hidden'][form='draft-ask']").map { |input| [ input["name"], input["value"] ] })
        .to eq([ [ "features[]", "0" ], [ "features[]", "2" ], [ "grouping_id", grouping.id.to_s ] ])
      expect(html.at_css("form#draft-ask[hidden]")["action"]).to eq("/post_drafts")
      expect(form.css("form")).to be_empty
      to_x = form.at_css("button[name='to_x']")
      expect([ to_x["formtarget"], to_x["data-turbo"], to_x["data-action"] ]).to eq([ "_blank", "false", "composer#sent" ])
    end

    it "is not offered again while it waits in the box" do
      expect(page.css(".dt-draft")).to be_empty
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
