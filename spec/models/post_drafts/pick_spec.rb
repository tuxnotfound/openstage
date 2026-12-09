require "rails_helper"

RSpec.describe PostDrafts::Pick do
  let(:user) { create(:user) }
  let(:repo) { create(:github_repo, user: user, name: "shipnote", full_name: "nora/shipnote") }
  let!(:commits) { 4.times.map { |index| create(:entry, user: user, repo_name: repo.full_name, occurred_at: (4 - index).hours.ago) } }
  let!(:grouping) do
    create(:post_draft_grouping, user: user, github_repo: repo, commit_ids: commits.map(&:id),
                                 features: [ { "name" => "Digest", "ids" => [ commits[0].id, commits[3].id ] }, { "name" => "Widget", "ids" => commits[1..2].map(&:id) } ])
  end

  def pick
    described_class.new(user, repo, PostDrafts::Offer.new(user))
  end

  def posted(ids, at: 1.hour.ago)
    create(:post_draft, user: user, github_repo: repo, commit_ids: ids, entry: create(:entry, user: user, source: "manual"), created_at: at)
  end

  it "lists the features, the one whose commits reached the page last first, each with its place in the grouping and its commits" do
    expect(pick.features.map(&:to_h)).to eq([ { index: 0, name: "Digest", commits: 2, posted: false }, { index: 1, name: "Widget", commits: 2, posted: false } ])
  end

  it "marks a feature posted once posted drafts of the week said all its commits" do
    posted([ commits[1].id ])
    posted([ commits[2].id, commits[0].id ])
    posted([ commits[3].id ], at: 8.days.ago)
    create(:post_draft, user: user, github_repo: repo, commit_ids: [ commits[3].id ])

    expect(pick.features.map { |feature| [ feature.name, feature.posted ] }).to eq([ [ "Digest", false ], [ "Widget", true ] ])
  end

  it "drops what left the week, and a feature left with nothing" do
    Entry.where(id: commits[1..2]).update_all(landed_at: 8.days.ago)

    expect(pick.features.map { |feature| [ feature.name, feature.commits ] }).to eq([ [ "Digest", 2 ] ])
  end

  it "has no grouping once a commit reached the page after it was made, nor another builder's" do
    create(:entry, user: user, repo_name: repo.full_name, occurred_at: 1.minute.ago)
    expect([ pick.grouping, pick.features ]).to eq([ nil, [] ])

    expect(described_class.new(create(:user), repo, PostDrafts::Offer.new(user)).grouping).to be_nil
  end
end
