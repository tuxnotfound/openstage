require "rails_helper"

RSpec.describe Projects::ReorderService do
  let(:user) { create(:user) }
  # Four projects on the stage, busiest first: p0 has four commits, p3 one.
  let!(:repos) do
    Array.new(4) do |i|
      create(:github_repo, user: user, name: "p#{i}", full_name: "me/p#{i}").tap do |repo|
        (4 - i).times { create(:entry, user: user, repo_name: repo.full_name) }
      end
    end
  end

  def reorder(*picked)
    described_class.new(user: user, ids: picked.map { |i| repos[i].id.to_s })
  end

  it "pins every coloured project in the order dragged, which the stage then shows" do
    reorder(2, 0, 3, 1).call!

    expect(user.github_repos.pinned_names).to eq(%w[me/p2 me/p0 me/p3 me/p1])
    expect(Progress::Projects.new(user.entries.counted_on_page, pinned: user.github_repos.pinned_names).all.sort_by(&:rank).map(&:repo))
      .to eq(%w[me/p2 me/p0 me/p3 me/p1])
  end

  it "writes only the rows whose place changed" do
    reorder(0, 1, 2, 3).call!

    expect { reorder(1, 0, 2, 3).call! }.not_to(change { repos[2].reload.updated_at })
    expect(user.github_repos.pinned_names).to eq(%w[me/p1 me/p0 me/p2 me/p3])
  end

  it "refuses a list that left a coloured project out, named one twice or named another's, and saves none of it" do
    stranger = create(:github_repo, full_name: "them/x")
    refusals = [ reorder(1, 0, 2), reorder(1, 0, 2, 2), described_class.new(user: user, ids: [ *repos.map(&:id), stranger.id ]) ]

    refusals.each do |service|
      expect(service.call).to be(false)
      expect(service.errors.full_messages).to eq([ "Your projects changed since the page loaded. Reload it and try again." ])
    end
    expect(user.github_repos.pinned_names).to eq([])
  end

  it "keeps a project hidden from the stage out of the colours" do
    repos[3].update!(included: false)

    expect(reorder(3, 2, 1, 0).call).to be(false)
    reorder(2, 1, 0).call!
    expect(user.github_repos.pinned_names).to eq(%w[me/p2 me/p1 me/p0])
  end

  it "needs at least two projects to order" do
    repos[1..].each { |repo| repo.update!(included: false) }

    expect(reorder(0).call).to be(false)
  end
end
