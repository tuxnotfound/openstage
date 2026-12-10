require "rails_helper"
require "support/env_helper"

# Asking for a draft and posting it. No example calls the model: WebMock
# answers api.anthropic.com.
RSpec.describe "Drafted posts", type: :request do
  let(:url) { "https://api.anthropic.com/v1/messages" }
  let(:user) { create(:user) }
  let(:repo) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote") }

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }
  # Open to every builder, as at launch (PostDraft::OPEN).
  before { stub_const("PostDraft::OPEN", true) }

  let!(:commits) { create_list(:entry, 3, user: user, repo_name: repo.full_name, occurred_at: 1.day.ago) }
  let(:grouping) do
    create(:post_draft_grouping, user: user, github_repo: repo, commit_ids: commits.map(&:id), features: [ { "name" => "Weekly digest", "ids" => commits.map(&:id) } ])
  end
  let(:ask) { { github_repo_id: repo.id, grouping_id: grouping.id, features: [ "0" ] } }

  def answer(text, model: "claude-opus-5-5")
    body = { id: "msg_1", type: "message", role: "assistant", model: model, content: [ { type: "text", text: text } ],
             stop_reason: "end_turn", stop_sequence: nil, usage: { input_tokens: 9_943, output_tokens: 307 } }
    stub_request(:post, url).to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: body.to_json)
  end

  describe "POST /post_drafts/features" do
    it "sends a visitor to sign in, and asks nothing" do
      post post_drafts_features_path, params: { github_repo_id: repo.id }

      expect(response).to redirect_to(root_path)
      expect(a_request(:post, url)).not_to have_been_made
    end

    context "signed in" do
      before { sign_in_as(user) }

      it "puts the project's commits into features and opens Draft an entry on them" do
        answer("Weekly digest: 1, 2, 3", model: "claude-haiku-5-5")
        post post_drafts_features_path, params: { github_repo_id: repo.id }

        expect(response).to redirect_to(dashboard_path(features: repo.id))
        expect(PostDraftGrouping.sole.features).to eq([ { "name" => "Weekly digest", "ids" => commits.map(&:id) } ])
      end

      it "says the draft did not arrive when the call fails" do
        stub_request(:post, url).to_return(status: 529, headers: { "Content-Type" => "application/json" },
                                           body: { type: "error", error: { type: "overloaded_error", message: "Overloaded" } }.to_json)
        post post_drafts_features_path, params: { github_repo_id: repo.id }

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:alert]).to eq("The draft did not arrive. Try again in a minute.")
      end

      it "does not find another builder's project" do
        post post_drafts_features_path, params: { github_repo_id: create(:github_repo).id }

        expect(response).to have_http_status(:not_found)
        expect(a_request(:post, url)).not_to have_been_made
      end
    end
  end

  describe "POST /post_drafts" do
    it "sends a visitor to sign in, and asks nothing" do
      post post_drafts_path, params: { github_repo_id: repo.id }

      expect(response).to redirect_to(root_path)
      expect(PostDraft.count).to eq(0)
    end

    context "signed in" do
      before { sign_in_as(user) }

      it "does not find another builder's project" do
        post post_drafts_path, params: { github_repo_id: create(:github_repo).id }

        expect(response).to have_http_status(:not_found)
        expect(a_request(:post, url)).not_to have_been_made
      end

      it "brings a draft of the features picked back into the box" do
        answer("Readers can now get a weekly digest.")
        post post_drafts_path, params: ask

        expect(response).to redirect_to(dashboard_path(draft: PostDraft.last.id))
        expect(PostDraft.last).to have_attributes(post_draft_grouping: grouping, picked: [ 0 ], commit_ids: commits.map(&:id))
      end

      it "asks for a feature when none is picked" do
        post post_drafts_path, params: ask.except(:features)

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:alert]).to eq("Pick a feature to draft from.")
        expect(a_request(:post, url)).not_to have_been_made
      end

      it "says a decline in fixed words, never the model's own sentence" do
        answer("NO_POST\nThe titles only say 'Merge main into fix-digest'.")
        post post_drafts_path, params: ask

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq("No draft for shipnote. There was not enough in its 3 commits to write one.")
      end

      it "says the draft did not arrive when the call fails" do
        stub_request(:post, url).to_timeout
        post post_drafts_path, params: ask

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:alert]).to eq("The draft did not arrive. Try again in a minute.")
      end

      it "says the day's drafts are used: three on Free, ten on Pro" do
        create_list(:post_draft, 3, user: user, github_repo: repo)
        post post_drafts_path, params: ask
        expect(flash[:alert]).to eq("You have used today's three drafts.")

        user.update!(pro: true)
        create_list(:post_draft, 7, user: user, github_repo: repo)
        post post_drafts_path, params: ask
        expect(flash[:alert]).to eq("You have used today's ten drafts.")
        expect(a_request(:post, url)).not_to have_been_made
      end
    end
  end

  describe "POST /post_drafts/:id/entry" do
    let(:draft) { create(:post_draft, user: user, github_repo: repo) }
    let(:fields) do
      { entry: { entry_type: "shipped", post: "Readers can now get a weekly digest. It goes out on Mondays & in your zone.",
                 url: "", repo_name: "nora/shipnote", occurred_at: "2026-11-30T17:02" } }
    end

    it "sends a visitor to sign in, and posts nothing" do
      post post_draft_entry_path(draft), params: fields

      expect(response).to redirect_to(root_path)
      expect(Entry.manual.count).to eq(0)
    end

    context "signed in" do
      before { sign_in_as(user) }

      it "puts it on the stage with Post entry, and says so as today" do
        post post_draft_entry_path(draft), params: fields

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq("Entry posted.")
        expect(Entry.manual.sole).to have_attributes(title: "Readers can now get a weekly digest.", body: "It goes out on Mondays & in your zone.")
        expect(draft.reload).to have_attributes(entry: Entry.manual.sole, shared_on_x: false)
      end

      it "posts nothing with Post to X when Openstage has no X username, and keeps the draft in the box with the refusal" do
        post post_draft_entry_path(draft), params: fields.merge(to_x: "1")

        expect(response).to redirect_to(dashboard_path(draft: draft.id))
        expect(flash[:alert]).to eq("Add your X username to post to X.")
        expect(Entry.manual.count).to eq(0)
        expect(XSend.count).to eq(0)
      end

      context "with the builder's X username" do
        include ActiveJob::TestHelper

        it "posts nothing yet with Post to X: keeps the box as sent, looks for the post on X, and sends the tab to X's compose box" do
          user.update!(x_username: "nora_ships")
          post post_draft_entry_path(draft), params: fields.merge(to_x: "1")

          expect(response).to have_http_status(:see_other)
          expect(response.location).to eq("https://x.com/intent/tweet?text=Readers+can+now+get+a+weekly+digest.+It+goes+out+on+Mondays+%26+in+your+zone.")
          expect(flash[:notice].to_s).not_to start_with("Entry posted")
          expect(Entry.manual.count).to eq(0)
          expect(draft.reload.x_send.fields).to include("post" => "Readers can now get a weekly digest. It goes out on Mondays & in your zone.")
          expect(FindOnXJob).to have_been_enqueued.with(draft.x_send.id, draft.x_send.sent_at.iso8601(6))
        end

        it "takes it from Post to X's ask, saved for the next time" do
          post post_draft_entry_path(draft), params: fields.merge(to_x: "1", x_username: "@nora_ships")

          expect(user.reload.x_username).to eq("nora_ships")
          expect(user.show_x_username).to be(false)
          expect(Entry.manual.count).to eq(0)
          expect(FindOnXJob).to have_been_enqueued
        end

        it "keeps the draft in the box with the refusal for an X username X would not take" do
          post post_draft_entry_path(draft), params: fields.merge(to_x: "1", x_username: "nora ships!")

          expect(response).to redirect_to(dashboard_path(draft: draft.id))
          expect(flash[:alert]).to eq("X username takes letters, numbers and underscores, up to 15")
          expect(draft.reload.x_send).to be_nil
        end

        it "still puts it on the stage with Post entry while it waits" do
          user.update!(x_username: "nora_ships")
          post post_draft_entry_path(draft), params: fields.merge(to_x: "1")
          post post_draft_entry_path(draft), params: fields

          expect(flash[:notice]).to eq("Entry posted.")
          expect(draft.reload).to have_attributes(entry: Entry.manual.sole, shared_on_x: false)
          expect(draft.x_send.entry).to eq(Entry.manual.sole)
        end

        it "keeps the draft in the box with the refusal when the post is empty" do
          user.update!(x_username: "nora_ships")
          post post_draft_entry_path(draft), params: fields.deep_merge(entry: { post: "" }, to_x: "1")

          expect(response).to redirect_to(dashboard_path(draft: draft.id))
          expect(flash[:alert]).to eq("Title can't be blank")
          expect(draft.reload.x_send).to be_nil
        end
      end

      it "keeps the draft in the box with the refusal when the post is empty" do
        post post_draft_entry_path(draft), params: fields.deep_merge(entry: { post: "" })

        expect(response).to redirect_to(dashboard_path(draft: draft.id))
        expect(flash[:alert]).to eq("Title can't be blank")
        expect(draft.reload.entry).to be_nil
      end

      it "refuses a draft already posted" do
        2.times { post post_draft_entry_path(draft), params: fields }

        expect(flash[:alert]).to eq("This draft is already posted.")
        expect(Entry.manual.count).to eq(1)
      end

      it "does not find another builder's draft, or one that was declined" do
        post post_draft_entry_path(create(:post_draft)), params: fields
        expect(response).to have_http_status(:not_found)

        post post_draft_entry_path(create(:post_draft, user: user, github_repo: repo, status: "declined")), params: fields
        expect(response).to have_http_status(:not_found)
        expect(Entry.manual.count).to eq(0)
      end
    end
  end
end
