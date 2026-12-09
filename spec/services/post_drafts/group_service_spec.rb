require "rails_helper"
require "support/env_helper"

RSpec.describe PostDrafts::GroupService do
  let(:url) { "https://api.anthropic.com/v1/messages" }
  let(:user) { create(:user) }
  let(:repo) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote", description: "Changelogs your users read.") }

  around { |example| with_env("ANTHROPIC_API_KEY" => "sk-test") { example.run } }

  let!(:commits) do
    [ "Digest: a weekly option", "Bump rack", "Digest: send on Mondays", "Widget: unread count" ].each_with_index.map do |title, index|
      create(:entry, user: user, repo_name: repo.full_name, title: title, occurred_at: 2.days.ago + index.hours)
    end
  end

  def answer(text)
    body = { id: "msg_1", type: "message", role: "assistant", model: "claude-haiku-5-5", content: [ { type: "text", text: text } ],
             stop_reason: "end_turn", stop_sequence: nil, usage: { input_tokens: 1_210, output_tokens: 38 } }
    stub_request(:post, url).to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: body.to_json)
  end

  def service(for_repo = repo)
    described_class.new(user: user, repo: for_repo)
  end

  def ids(*places)
    commits.values_at(*places).map(&:id)
  end

  it "asks the small model to put the week's commits into features, and keeps them with the tokens they took" do
    stub = answer("Weekly digest: 1, 3\nMaintenance: 2\nUnread count widget: 4\n")
    group = service

    expect(group.call).to be(true)
    expect(group.grouping).to have_attributes(user: user, github_repo: repo, commit_ids: ids(0, 1, 2, 3), input_tokens: 1_210, output_tokens: 38,
                                              features: [ { "name" => "Weekly digest", "ids" => ids(0, 2) }, { "name" => "Maintenance", "ids" => ids(1) },
                                                          { "name" => "Unread count widget", "ids" => ids(3) } ])
    expect(stub.with { |request|
      body = JSON.parse(request.body)
      body["model"] == "claude-haiku-5-5" && body["system"].sole["text"] == Rails.root.join("config/prompts/post_draft_features.md").read &&
        body["messages"].sole["content"] == "Project: shipnote\nAbout: Changelogs your users read.\n\nCommits, oldest first:\n" \
                                            "1. Digest: a weekly option\n2. Bump rack\n3. Digest: send on Mondays\n4. Widget: unread count\n"
    }).to have_been_requested
  end

  it "groups the same commits once: asked again, it gives the kept grouping, also once a commit has left the week" do
    answer("Weekly digest: 1, 2, 3, 4")
    first = service.tap(&:call).grouping
    commits.first.update!(landed_at: 8.days.ago)

    expect(service.tap(&:call).grouping).to eq(first)
    expect(a_request(:post, url)).to have_been_made.once
  end

  it "groups again once a new commit reaches the page" do
    answer("Weekly digest: 1, 2, 3, 4")
    first = service.tap(&:call).grouping
    create(:entry, user: user, repo_name: repo.full_name, title: "Digest: a preview", occurred_at: 1.hour.ago)

    expect(service.tap(&:call).grouping).not_to eq(first)
    expect(a_request(:post, url)).to have_been_made.twice
  end

  it "reads a reply's lines loosely, keeps a commit in the first feature naming it, and puts what it left out last" do
    answer("Here are the groups:\n- Digest: weekly: 1, 3, 3, 9.\n* Widget: 3, 4\n")

    expect(service.tap(&:call).grouping.features).to eq([ { "name" => "Digest: weekly", "ids" => ids(0, 2) }, { "name" => "Widget", "ids" => ids(3) },
                                                          { "name" => "Other changes", "ids" => ids(1) } ])
  end

  it "keeps every commit in one feature when the reply names none" do
    answer("I could not group these.")

    expect(service.tap(&:call).grouping.features).to eq([ { "name" => "Other changes", "ids" => ids(0, 1, 2, 3) } ])
  end

  it "says the draft did not arrive when the call fails, reports it, and keeps nothing" do
    stub_request(:post, url).to_timeout
    expect(Rails.error).to receive(:report).with(an_instance_of(ApplicationGateway::ConnectionFailed), hash_including(handled: true))
    group = service

    expect(group.call).to be(false)
    expect(group.errors.full_messages).to eq([ "The draft did not arrive. Try again in a minute." ])
    expect(PostDraftGrouping.count).to eq(0)
  end

  it "refuses as a draft does, with no call: no key, another builder's project, none offered, no draft left" do
    other = create(:github_repo, name: "theirs")
    create_list(:entry, 3, user: other.user, repo_name: other.full_name, occurred_at: 1.day.ago)
    expect(service(other).tap(&:call).errors.full_messages).to eq([ "No such project." ])

    with_env("ANTHROPIC_API_KEY" => "") { expect(service.tap(&:call).errors.full_messages).to eq([ "The draft did not arrive. Try again in a minute." ]) }

    create_list(:post_draft, 3, user: user, github_repo: repo)
    expect(service.tap(&:call).errors.full_messages).to eq([ "You have used today's three drafts." ])

    Entry.update_all(landed_at: 8.days.ago)
    expect(service.tap(&:call).errors.full_messages).to eq([ "No draft for shipnote. It has fewer than 3 new commits." ])
    expect(a_request(:post, url)).not_to have_been_made
  end
end
