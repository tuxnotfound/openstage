require "rails_helper"

RSpec.describe CompareChartSerializer do
  let(:commits) { Progress::Numbers.find("commits") }
  let(:visits) { Progress::Numbers.find("visits") }
  let(:window) { Progress::Window.new(range: "90d", today: Date.new(2026, 10, 28), first_activity: Date.new(2026, 10, 19)) }

  def line(number, values)
    ProgressChart::Compare::Line.new(repo: "me/app", name: "app", rank: 0, color_class: "os-project-1", number: number, values: values, total: values.sum)
  end

  it "sends each line with its project, its colour and its number, and the tooltip's columns, with no note and no value on the gridlines" do
    customers = Progress::Numbers.find("customers")
    chart = ProgressChart::Compare.new(window: window, lines: [ line(customers, [ 3, 1 ]), line(visits, [ 0, 400 ]) ], numbers: [ customers, visits ])

    json = described_class.new(chart).as_json

    expect(json["paths"].map { |path| path.slice("colorClass", "number", "key", "bars") }).to eq([ { "colorClass" => "os-project-1", "number" => "visits", "key" => "me/app", "bars" => false },
                                                                                                   { "colorClass" => "os-project-1", "number" => "customers", "key" => "me/app", "bars" => false } ])
    expect(json["tips"]).to eq([ { "key" => "customers", "label" => "Paying customers", "line" => true }, { "key" => "visits", "label" => "Site visits", "line" => true } ])
    expect(json["columns"].last["rows"]).to eq([ { "key" => "me/app", "name" => "app", "colorClass" => "os-project-1", "values" => %w[1 400] } ])
    expect(json["ticks"].pluck("value")).to eq([ nil, nil ])
    expect(json["ticks"].pluck("values")).to eq([ [ { "key" => "customers", "label" => "2" }, { "key" => "visits", "label" => "200" } ],
                                                  [ { "key" => "customers", "label" => "4" }, { "key" => "visits", "label" => "400" } ] ])
    expect(json).to include("indexed" => true, "base" => 280.0, "note" => nil, "none" => "Nothing this week", "axis" => [ "Oct 19", "Today" ])
  end

  it "sends commits as bars, first, under the lines, and where the lines' foot stands over them" do
    chart = ProgressChart::Compare.new(window: window, lines: [ line(commits, [ 3, 1 ]), line(visits, [ 0, 400 ]) ], numbers: [ commits, visits ])

    json = described_class.new(chart).as_json

    expect(json["paths"].map { |path| path.slice("number", "bars") }).to eq([ { "number" => "commits", "bars" => true }, { "number" => "visits", "bars" => false } ])
    expect(json["ticks"].map { |tick| [ tick["value"], tick["values"] ] }).to eq([ [ "200", [] ], [ "400", [] ] ])
    expect(json).to include("indexed" => false, "base" => 196.0)
  end

  it "heads the tooltip's columns with each number with lines and, with no line, the number beside it, each row's values in their order" do
    chart = ProgressChart::Compare.new(window: window, lines: [ line(visits, [ 0, 400 ]) ], beside: [ line(Progress::Numbers.find("site_visitors"), [ 0, 120 ]) ],
                                       numbers: [ visits ])

    json = described_class.new(chart).as_json

    expect(json["tips"]).to eq([ { "key" => "visits", "label" => "Site visits", "line" => true }, { "key" => "site_visitors", "label" => "Site visitors", "line" => false } ])
    expect(json["columns"].last["rows"].sole["values"]).to eq(%w[400 120])
    expect(json["paths"].pluck("number")).to eq(%w[visits])
    expect(json).to include("indexed" => false, "note" => nil)
  end

  it "sends each mark with where it sits and its entries newest first, a screen reader's label naming the newest" do
    item = lambda do |id, title, day, type, kind|
      Progress::TallyService::Item.new(entry: Entry.new(id: id, title: title, repo_name: "me/app", entry_type: type), date: Date.new(2026, 10, day), kind: kind, listed: true)
    end
    chart = ProgressChart::Compare.new(window: window, lines: [ line(commits, [ 3, 1 ]) ], numbers: [ commits ],
                                       items: [ item.call(7, "Beta", 26, "posted", :published), item.call(8, "Launch", 27, "milestone", :shipped) ])

    mark = described_class.new(chart).as_json["marks"].sole
    expect(mark).to include("key" => "me/app", "number" => "commits", "colorClass" => "os-project-1", "column" => 1, "badge" => "milestone",
                            "label" => "Milestone: Launch, Oct 27, and 1 more")
    expect(mark["entries"]).to eq([ { "id" => 8, "title" => "Launch", "badge" => "milestone", "kind" => "Milestone", "date" => "Oct 27" },
                                    { "id" => 7, "title" => "Beta", "badge" => "published", "kind" => "Published", "date" => "Oct 26" } ])
  end

  it "sends a chart of one number with its values on the gridlines and no note" do
    chart = ProgressChart::Compare.new(window: window, lines: [ line(commits, [ 3, 1 ]) ], numbers: [ commits ])

    json = described_class.new(chart).as_json
    expect(json["ticks"].pluck("value", "values")).to eq([ [ "2", [] ], [ "4", [] ] ])
    expect(json).to include("indexed" => false, "note" => nil)
  end
end
