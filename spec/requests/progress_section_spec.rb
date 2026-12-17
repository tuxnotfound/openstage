require "rails_helper"
require "support/progress_data"

RSpec.describe "The public page's chart and what shipped" do
  include ProgressData

  let(:user) { create(:user, username: "tux") }
  let(:today) { ProgressData::TODAY.to_date }

  before do
    seed_progress_data(user)
    travel_to ProgressData::TODAY
  end

  def panel
    Nokogiri::HTML(response.body).at_css("section[aria-label='Profile']")
  end

  def shipped
    Nokogiri::HTML(response.body).at_css("section[aria-labelledby='whats-new']").text.squish
  end

  # The number the page reads out over the chart, and what it counts.
  def readout
    panel.css(".os-stage-read .os-hero-big, .os-stage-read .os-hero-what").map { |each| each.text.squish }
  end

  def table_rows
    panel.css("[data-chart-row]").map { |row| row.text.squish }
  end

  it "opens on the last 30 days, every project, its number read out over the chart and no share bar" do
    get "/tux"

    expect(readout).to eq([ progress_commits((today - 29)..today).to_s, "commits, last 30 days" ])
    expect(panel.css(".os-big, .os-sharebar")).to be_empty
    expect(panel.text).not_to include("active days")
    expect(table_rows.first).to eq("openstage Only Commits #{progress_commits((today - 29)..today, [ 0 ])}")
    expect(shipped).to include("6 in the last 30 days", "Trained on me is live!!")
  end

  it "counts 30 and 90 days in the readout and in each project's row" do
    get "/tux", params: { range: "30d" }
    expect(readout).to eq([ progress_commits((today - 29)..today).to_s, "commits, last 30 days" ])

    get "/tux", params: { range: "90d" }
    monday = today - (today.cwday - 1) - 84
    expect(readout).to eq([ progress_commits(monday..today).to_s, "commits, last 90 days" ])
    expect(table_rows.last).to end_with(progress_commits(monday..today, [ ProgressData::RANKED.last ]).to_s)
  end

  # The work began in March 2026, so 12 months are drawn from March: 8
  # points. A bar stands in the middle of its point's share of the chart.
  it "draws each point's commits as bars, from the first commit" do
    { "30d" => [ "Commits per day by project, last 30 days", 30 ],
      "90d" => [ "Commits per week by project, last 90 days", 13 ],
      "12m" => [ "Commits per month by project, last 12 months", 8 ] }.each do |range, (label, points)|
      get "/tux", params: { range: range }

      expect(panel.at_css("svg[role='img']")["aria-label"]).to eq(label)
      bars = panel.css("svg[role='img'] path[data-number='commits']").flat_map { |path| path["d"].scan(/M([\d.]+) [\d.]+h([\d.]+)/) }
      at = bars.map { |left, width| ((left.to_f + (width.to_f / 2)) * points / 1000.0) - 0.5 }
      expect(at).to be_present
      expect(at).to all(satisfy { |point| (point - point.round).abs < 0.01 && point.round.between?(0, points - 1) })
    end
  end

  it "draws nothing, adds no note and shows no number when the window holds nothing" do
    travel_to ProgressData::TODAY + 60.days
    get "/tux", params: { range: "30d" }

    expect(panel.text).not_to include("No commits in the last 30 days.")
    expect(readout).to eq([])
    expect(shipped).to include("Nothing shipped or published in the last 30 days.")
    expect(panel.css("svg[role='img'] path")).to be_empty
  end

  it "scopes the page to the projects picked, counting only tagged entries, from the old links too" do
    get "/tux", params: { repo: progress_repo(4) }

    expect(readout).to eq([ progress_commits((today - 29)..today, [ 4 ]).to_s, "commits, last 30 days" ])
    expect(shipped).to include("Trained on me is live!!")

    get "/tux", params: { projects: progress_repo(0) }
    expect(shipped).to include("No entries tagged openstage in the last 30 days.")
  end

  # A row's box, which comes first in its header: a link to its view, current
  # while the row is in view.
  def box_for(name)
    panel.css("[data-chart-row] th > span > :first-child").find { |box| box.text.squish == name }
  end

  def query_of(link)
    Rack::Utils.parse_query(URI(link["href"]).query)
  end

  it "switches a project in or out with its box in the table, keeping the window on every link" do
    get "/tux", params: { range: "90d" }
    box = box_for("openstage")

    expect(box["aria-current"]).to eq("true")
    expect(query_of(box)).to eq("range" => "90d", "projects" => ProgressData::RANKED.drop(1).map { |i| progress_repo(i) }.join(","))

    get box["href"]
    expect(box_for("openstage")["aria-current"]).to be_nil
    expect(box_for("openstage")["href"]).to eq("/tux?range=90d")
    expect(panel.at_css("[data-chart-table] a", text: "Show all")["href"]).to eq("/tux?range=90d")
    windows = panel.css("[aria-label='Time range'] a").to_h { |a| [ a.text, query_of(a) ] }
    expect(windows["30 days"].keys).to eq([ "projects" ])
    expect(windows["12 months"]).to include("range" => "12m")
  end

  it "shows one project alone with Only, and keeps the last project in view on" do
    get "/tux", params: { range: "90d" }
    only = panel.at_css("[data-chart-row='#{progress_repo(1)}'] a[aria-label='Show only wheels-off']")
    expect(query_of(only)).to eq("range" => "90d", "projects" => progress_repo(1))

    get "/tux", params: { projects: progress_repo(0) }
    expect(box_for("openstage")).to have_attributes(name: "span")
    expect(box_for("openstage").to_h.slice("role", "aria-disabled", "aria-current")).to eq("role" => "link", "aria-disabled" => "true", "aria-current" => "true")
    expect(box_for("wheels-off")["aria-current"]).to be_nil
    expect(panel.at_css("[data-chart-row='#{progress_repo(0)}'] a[aria-label^='Show only']")).to be_nil
  end

  it "draws the bars alone, with no numbered discs or list beside the chart" do
    get "/tux", params: { range: "12m" }

    expect(panel.css(".os-disc")).to be_empty
    expect(panel.css("ol")).to be_empty
    expect(panel.css("svg[role='img'] path[class*='fill-(--project)']").size).to eq(7)
    expect(panel.css("svg[role='img'] path[stroke-width]")).to be_empty
  end

  # The tag line is on the builder's dashboard (entry_projects_spec).
  it "shows nobody the tag line, the owner included, and nobody Make a card" do
    get "/tux"
    expect(panel.text).not_to include("have no project")

    sign_in_as(user)
    get "/tux"
    expect(panel.at_css("turbo-frame#progress_card")).to be_nil
    expect(panel.text).not_to include("have no project", "Tag them")
  end

  it "shows several projects at once, and the rest of the page follows them" do
    create(:entry, user: user, repo_name: progress_repo(1), title: "A wheels-off commit", occurred_at: 1.hour.ago)
    create(:entry, user: user, repo_name: progress_repo(2), title: "A goal_atlas commit", occurred_at: 1.hour.ago)
    get "/tux", params: { projects: [ progress_repo(0), progress_repo(1) ].join(",") }

    expect(panel.css("[data-chart-row] th > span > [aria-current='true']").map { |box| box.text.squish }).to eq(%w[openstage wheels-off])
    expect(response.body).to include("A wheels-off commit")
    expect(response.body).not_to include("A goal_atlas commit")
  end

  it "keeps each number's own line on the first paint, as the URL orders them" do
    get "/tux", params: { show: "commits" }

    expect(panel.css("svg[role='img'] path[data-number='commits']").map { |path| [ path["class"][/fill-\S+/], path["stroke-dasharray"] ] }.uniq).to eq([ [ "fill-(--project)", nil ] ])
    expect(panel.css("[aria-label='Time range'] a").find { |a| a.text == "90 days" }["href"]).to eq("/tux?range=90d")
  end
end
