require "rails_helper"
require "support/env_helper"

# Shut, PostDraft::OPEN keeps drafted posts the owner's alone: a builder meets
# none of it, and the landing and llms.txt keep their words without it. Open
# since launch; the switch stays to shut them again. No example calls the model.
RSpec.describe "Drafted posts, shut to all but the owner", type: :request do
  before { stub_const("PostDraft::OPEN", false) }

  let(:owner) { create(:user, github_username: "tuxnotfound", username: "tuxnotfound") }
  let(:builder) { create(:user, username: "nora") }

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }

  def offered_to(user)
    repo = create(:github_repo, user: user, name: "shipnote", full_name: "#{user.username}/shipnote")
    3.times { |i| create(:entry, user: user, title: "Commit #{i}", repo_name: repo.full_name, occurred_at: 1.day.ago) }
    repo
  end

  def draft_button?
    get "/dashboard"
    Nokogiri::HTML(response.body).at_css(".dt-draft").present?
  end

  it "offers the owner Draft an entry" do
    offered_to(owner)
    sign_in_as(owner)

    expect(draft_button?).to be(true)
  end

  it "offers a builder nothing, and answers their asks and their post with a 404" do
    repo = offered_to(builder)
    draft = create(:post_draft, user: builder, github_repo: repo)
    sign_in_as(builder)

    expect(draft_button?).to be(false)
    post post_drafts_features_path, params: { github_repo_id: repo.id }
    expect(response).to have_http_status(:not_found)
    post post_drafts_path, params: { github_repo_id: repo.id }
    expect(response).to have_http_status(:not_found)
    post post_draft_entry_path(draft), params: { entry: { post: "Readers can now get a weekly digest." } }
    expect(response).to have_http_status(:not_found)
    expect([ PostDraft.count, builder.entries.manual.count ]).to eq([ 1, 0 ])
  end

  it "offers drafts in the owner's weekly email and not in a builder's" do
    travel_to Time.utc(2026, 10, 23, 13) # a Friday, as the emails go out
    offered_to(owner)
    offered_to(builder)

    expect(WeeklyMailer.week_ready(owner).text_part.body.to_s).to include("draft an entry from your commits")
    expect(WeeklyMailer.week_ready(builder).text_part.body.to_s).not_to include("draft an entry")
  end

  it "keeps the landing's answer and llms.txt without drafts" do
    get "/"
    expect(response.body).to include("never ranks or rewrites what you wrote. Share your stage wherever you like")
    expect(response.body).not_to include("drafts a post")

    get "/llms.txt"
    expect(response.body).not_to include("Draft an entry")
  end
end
