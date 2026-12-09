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

  it "offers the projects before Post entry, folded and open, busiest first, each a button that asks for its draft" do
    html = page

    expect(html.at_css(".dt-box-head > .dt-week")).to be_present
    ask = html.at_css("form#draft-ask[hidden]")
    expect([ ask["action"], ask["method"] ]).to eq([ "/post_drafts", "post" ])
    expect(places(html).size).to eq(2)
    places(html).each do |acts|
      expect(acts.element_children.map { |part| part.name == "input" ? part["value"] : part.at_css("summary.os-btn2").text.squish })
        .to eq([ "Draft an entry", "Post entry" ])
      expect(acts.at_css("details.dt-draft")["data-controller"]).to eq("dropdown")
      rows = acts.css(".dt-draft-list button")
      expect(rows.map { |row| [ row["type"], row["form"], row["name"], row["value"], row.text.squish ] })
        .to eq([ [ "submit", "draft-ask", "github_repo_id", shipnote.id.to_s, "shipnote16 commits" ], [ "submit", "draft-ask", "github_repo_id", quietmail.id.to_s, "quietmail3 commits" ] ])
      expect([ rows.first["aria-label"], rows.first["data-turbo-submits-with"] ]).to eq([ "Draft an entry about shipnote, from 16 commits", "Drafting…" ])
    end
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
    create(:entry, user: user, source: "manual", entry_type: "note", repo_name: shipnote.full_name, occurred_at: 1.hour.ago)
    create(:entry, user: user, source: "manual", entry_type: "note", repo_name: quietmail.full_name, occurred_at: 1.hour.ago)

    expect(page.css(".dt-draft, .dt-acts, #draft-ask")).to be_empty
  end

  it "says no drafts are left today in the button's place, not as a button" do
    create_list(:post_draft, 3, user: user, github_repo: shipnote)
    html = page

    expect(html.css(".dt-box details, #draft-ask, [form='draft-ask']")).to be_empty
    expect(places(html).map { |acts| acts.at_css("span.os-btn2[aria-disabled='true']").text }).to eq([ "No drafts left today" ] * 2)
  end

  describe "a draft in the box" do
    let(:draft) { create(:post_draft, user: user, github_repo: shipnote, commits_count: 16, text: "In shipnote you can now schedule a note.") }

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
      expect(html.at_css("form#draft-ask[hidden]")["action"]).to eq("/post_drafts")
      expect(form.css("form")).to be_empty
      to_x = form.at_css("button[name='to_x']")
      expect([ to_x["formtarget"], to_x["data-turbo"], to_x["data-action"] ]).to eq([ "_blank", "false", "composer#sent" ])
    end

    it "is not offered again while it waits in the box" do
      expect(page.css(".dt-draft")).to be_empty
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
