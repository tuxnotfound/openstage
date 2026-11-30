require "rails_helper"
require "support/env_helper"

# The entry box's Draft a post, and a draft in the box (DRAFTED_POSTS_BUILD.md).
RSpec.describe "Dashboard, drafted posts", type: :request do
  let(:user) { create(:user, username: "nora") }
  let(:shipnote) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote") }
  let(:quietmail) { create(:github_repo, user: user, name: "quietmail", full_name: "nora/quietmail") }

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }

  before do
    create_list(:entry, 16, user: user, repo_name: shipnote.full_name, occurred_at: 1.day.ago)
    create_list(:entry, 3, user: user, repo_name: quietmail.full_name, occurred_at: 2.days.ago)
    sign_in_as(user)
  end

  def page
    get "/dashboard", params: @params
    Nokogiri::HTML(response.body)
  end

  it "offers the projects after the week's sentence, busiest first, each a button that asks for its draft" do
    box = page.at_css(".dt-box-head .dt-box-side")

    expect(box.at_css(".dt-week")).to be_present
    expect(box.at_css("details.dt-draft[data-controller='dropdown'] > summary.dt-ask").text.squish).to eq("Draft a post")
    rows = box.css(".dt-draft-list form.button_to")
    expect(rows.map { |row| [ row["action"], row.at_css("input[name='github_repo_id']")["value"], row.at_css("button").text.squish ] })
      .to eq([ [ "/post_drafts", shipnote.id.to_s, "shipnote16 commits" ], [ "/post_drafts", quietmail.id.to_s, "quietmail3 commits" ] ])
    expect(rows.first.at_css("button")["aria-label"]).to eq("Draft a post about shipnote, from 16 commits")
    expect(rows.first.at_css("button")["data-turbo-submits-with"]).to eq("Drafting…")
  end

  it "shows the box as today without a key" do
    with_env("ANTHROPIC_API_KEY" => "") do
      expect(page.css(".dt-box-side, .dt-draft, .dt-ask")).to be_empty
      expect(page.at_css(".dt-box-head > .dt-week")).to be_present
    end
  end

  it "shows the box as today with nothing to offer" do
    create(:entry, user: user, source: "manual", entry_type: "note", repo_name: shipnote.full_name, occurred_at: 1.hour.ago)
    create(:entry, user: user, source: "manual", entry_type: "note", repo_name: quietmail.full_name, occurred_at: 1.hour.ago)

    expect(page.css(".dt-box-side, .dt-draft, .dt-ask")).to be_empty
  end

  it "says no drafts are left today in the button's place, not as a button" do
    create_list(:post_draft, 3, user: user, github_repo: shipnote)

    side = page.at_css(".dt-box-side")
    expect(side.css("details, button, a")).to be_empty
    expect(side.at_css("span.dt-ask[aria-disabled='true']").text).to eq("No drafts left today")
  end

  describe "a draft in the box" do
    let(:draft) { create(:post_draft, user: user, github_repo: shipnote, commits_count: 16, text: "In shipnote you can now schedule a note.") }

    before { @params = { draft: draft.id } }

    it "says AI wrote it, from what, then Draft again and Clear; holds the box open on one field, the post" do
      html = page
      expect(html.at_css(".dt-box[data-controller='composer']")["data-composer-held-value"]).to eq("true")
      expect(html.at_css(".dt-box-side .dt-week").text.squish)
        .to eq("Draft AI wrote this from 16 commits to shipnote. Read it before it goes out under your name.")
      again = html.at_css(".dt-box-side .dt-acts form.button_to")
      expect([ again["action"], again.at_css("input[name='github_repo_id']")["value"], again.at_css("button.dt-ask").text ]).to eq([ "/post_drafts", shipnote.id.to_s, "Draft again" ])
      expect(html.at_css(".dt-box-side .dt-acts a.dt-ask")).to have_attributes(text: "Clear")
      expect(html.at_css(".dt-box-side .dt-acts a.dt-ask")["href"]).to eq("/dashboard")

      form = html.at_css("form.dt-form.draft.open")
      expect(form["action"]).to eq("/post_drafts/#{draft.id}/entry")
      expect(form.css("input[name='entry[title]'], textarea[name='entry[body]'], .dt-line, .dt-shut")).to be_empty
      post = form.at_css("textarea.dt-area[name='entry[post]']")
      expect([ post.text.strip, post["placeholder"], post["aria-label"] ]).to eq([ "In shipnote you can now schedule a note.", "Your post", "Your post" ])
      expect(form.at_css("input[name='entry[entry_type]'][checked]")["value"]).to eq("shipped")
      expect(form.at_css("input[name='entry[repo_name]']")["value"]).to eq("nora/shipnote")
      expect(form.css(".dt-send .dt-acts > *").map { |button| [ button["class"], button.name == "input" ? button["value"] : button.text ] })
        .to eq([ [ "os-btn2", "Post entry" ], [ "os-btn", "Post to X" ] ])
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
