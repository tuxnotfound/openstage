require "rails_helper"

# A project's npm package, named or cleared on its own view
# (Projects::SetPackageService), and its stars and downloads there.
RSpec.describe "A project's npm package", type: :request do
  let(:user) { create(:user) }
  let!(:repo) { create(:github_repo, user: user, name: "tool", full_name: "me/tool", stars_count: 26) }
  let(:json) { { "Content-Type" => "application/json" } }

  before { sign_in_as(user) }

  def row(id)
    Nokogiri::HTML(response.body).at_css("##{id}")
  end

  it "saves a package npm says comes from the repo, and shows its weekly downloads with their switch" do
    stub_request(:get, "https://registry.npmjs.org/tool/latest").to_return(status: 200, headers: json, body: { repository: "github:me/tool" }.to_json)

    patch "/projects/#{repo.id}/package", params: { package: "tool" }
    expect(response).to redirect_to(edit_project_path(repo, anchor: "downloads"))
    expect(flash[:notice]).to eq("tool saved.")

    repo.update!(npm_week_downloads: 12_480)
    get "/projects/#{repo.id}/edit"
    expect(row("downloads").text.squish).to include("Weekly downloads 12,480", "From npm, tool.", "Shown")
    expect(row("downloads").at_css("input[name='package']")["value"]).to eq("tool")
  end

  it "says why it refuses one, and shows downloads to set up with no switch" do
    stub_request(:get, "https://registry.npmjs.org/other/latest").to_return(status: 200, headers: json, body: { repository: "github:them/other" }.to_json)

    patch "/projects/#{repo.id}/package", params: { package: "other" }
    expect(flash[:alert]).to eq("npm says other comes from github:them/other, not me/tool.")

    get "/projects/#{repo.id}/edit"
    expect(row("downloads").text.squish).to include("From npm. Not counted yet.")
    expect(row("downloads").at_css("button[role='switch']")).to be_nil
  end

  it "shows the stars from GitHub with their switch" do
    get "/projects/#{repo.id}/edit"

    expect(Nokogiri::HTML(response.body).at_css("button[aria-label=\"Show stars on tool's page\"]")["aria-checked"]).to eq("true")
  end

  it "keeps another builder's project out of reach" do
    other = create(:github_repo, full_name: "them/x")

    patch "/projects/#{other.id}/package", params: { package: "x" }

    expect(response).to have_http_status(:not_found)
  end
end
