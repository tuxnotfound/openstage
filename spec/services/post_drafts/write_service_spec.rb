require "rails_helper"
require "support/env_helper"

RSpec.describe PostDrafts::WriteService do
  let(:url) { "https://api.anthropic.com/v1/messages" }
  let(:user) { create(:user) }
  let(:repo) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote") }

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }

  before do
    create_list(:entry, 3, user: user, repo_name: repo.full_name, occurred_at: 1.day.ago)
  end

  def answer(text, status: 200)
    body = { id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5", content: [ { type: "text", text: text } ],
             stop_reason: "end_turn", stop_sequence: nil,
             usage: { input_tokens: 9_943, cache_creation_input_tokens: 0, cache_read_input_tokens: 0, output_tokens: 307 } }
    stub_request(:post, url).to_return(status: status, headers: { "Content-Type" => "application/json" }, body: body.to_json)
  end

  def service(for_repo = repo)
    described_class.new(user: user, repo: for_repo)
  end

  it "asks the model with the prompt and the project's record, and keeps the draft with what it read and took" do
    stub = answer("Readers can now get a weekly digest. It goes out on Mondays.")
    write = service

    expect(write.call).to be(true)
    expect(write.draft).to have_attributes(user: user, github_repo: repo, status: "drafted", text: "Readers can now get a weekly digest. It goes out on Mondays.",
                                           commits_count: 3, input_tokens: 9_943, output_tokens: 307, entry: nil, shared_on_x: false)
    expect(write.draft.period_end - write.draft.period_start).to be_within(1).of(7.days)
    expect(stub.with { |request|
      body = JSON.parse(request.body)
      body["system"] == [ { "type" => "text", "text" => Rails.root.join("config/prompts/post_draft.md").read } ] &&
        body["messages"].sole["content"].start_with?("Project: shipnote\n")
    }).to have_been_requested
  end

  it "keeps a decline with the model's sentence, for /admin" do
    answer("NO_POST\nThe titles only say 'sync'.")
    write = service

    expect(write.call).to be(true)
    expect(write.draft).to have_attributes(status: "declined", text: "The titles only say 'sync'.", output_tokens: 307)
  end

  it "keeps a failure with no text, reports it, and says the draft did not arrive" do
    stub_request(:post, url).to_return(status: 529, headers: { "Content-Type" => "application/json" },
                                       body: { type: "error", error: { type: "overloaded_error", message: "Overloaded" } }.to_json)
    expect(Rails.error).to receive(:report).with(an_instance_of(ApplicationGateway::ServerError), hash_including(handled: true))
    write = service

    expect(write.call).to be(false)
    expect(write.errors.full_messages).to eq([ "The draft did not arrive. Try again in a minute." ])
    expect(write.draft).to have_attributes(status: "failed", text: nil, input_tokens: nil, commits_count: 3)
  end

  describe "refusing, with no call" do
    after { expect(a_request(:post, url)).not_to have_been_made }

    it "refuses without a key" do
      with_env("ANTHROPIC_API_KEY" => "") do
        expect(service.tap(&:call).errors.full_messages).to eq([ "The draft did not arrive. Try again in a minute." ])
      end
    end

    it "refuses another builder's project" do
      other = create(:github_repo, name: "theirs")
      create_list(:entry, 3, user: other.user, repo_name: other.full_name, occurred_at: 1.day.ago)

      expect(service(other).tap(&:call).errors.full_messages).to eq([ "No such project." ])
      expect(PostDraft.count).to eq(0)
    end

    it "refuses a project not offered now" do
      create(:entry, user: user, repo_name: repo.full_name, source: "manual", entry_type: "note", occurred_at: 1.hour.ago)

      expect(service.tap(&:call).errors.full_messages).to eq([ "No draft for shipnote. It has fewer than 3 new commits." ])
    end

    it "refuses an eleventh draft the same day on Pro, saying the number only then" do
      user.update!(pro: true)
      create_list(:post_draft, 10, user: user, github_repo: repo)

      expect(service.tap(&:call).errors.full_messages).to eq([ "You have used today's ten drafts." ])
    end

    it "refuses a fourth draft the same day on Free, failures aside" do
      create_list(:post_draft, 2, user: user, github_repo: repo)
      create(:post_draft, user: user, github_repo: repo, status: "declined")
      create(:post_draft, user: user, github_repo: repo, status: "failed")

      expect(service.tap(&:call).errors.full_messages).to eq([ "You have used today's three drafts." ])
    end
  end

  it "counts a failure out of the day's three" do
    create(:post_draft, user: user, github_repo: repo)
    create(:post_draft, user: user, github_repo: repo, status: "declined")
    create_list(:post_draft, 2, user: user, github_repo: repo, status: "failed")
    answer("A post.")

    expect(service.call).to be(true)
  end
end
