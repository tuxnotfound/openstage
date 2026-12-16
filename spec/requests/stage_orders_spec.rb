require "rails_helper"

# Dragging the projects with a colour into another order on the dashboard's
# Projects tab (Projects::ReorderService).
RSpec.describe "The stage's order", type: :request do
  let(:user) { create(:user) }
  let!(:repos) do
    Array.new(3) do |i|
      create(:github_repo, user: user, name: "p#{i}", full_name: "me/p#{i}").tap do |repo|
        (3 - i).times { create(:entry, user: user, repo_name: repo.full_name) }
      end
    end
  end
  let(:json) { { "Accept" => "application/json", "Content-Type" => "application/json" } }

  it "saves the order dragged, answering the script with no content" do
    sign_in_as(user)

    patch "/stage_order", params: { ids: [ repos[2].id, repos[0].id, repos[1].id ] }.to_json, headers: json

    expect(response).to have_http_status(:no_content)
    expect(user.github_repos.pinned_names).to eq(%w[me/p2 me/p0 me/p1])
  end

  it "says why it refuses an order that no longer names every coloured project" do
    sign_in_as(user)

    patch "/stage_order", params: { ids: [ repos[1].id, repos[0].id ] }.to_json, headers: json

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body).to eq("error" => "Your projects changed since the page loaded. Reload it and try again.")
  end

  it "needs its builder signed in" do
    patch "/stage_order", params: { ids: repos.map(&:id) }.to_json, headers: json

    expect(user.github_repos.pinned_names).to eq([])
  end
end
