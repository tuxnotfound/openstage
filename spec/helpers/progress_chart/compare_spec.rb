require "rails_helper"

RSpec.describe ProgressChart::Compare do
  let(:commits) { Progress::Numbers.find("commits") }
  let(:visits) { Progress::Numbers.find("visits") }
  let(:customers) { Progress::Numbers.find("customers") }

  # Wednesday Oct 28; the work began on Monday Oct 19, so the 90-day view
  # has two weekly points and the 30-day view ten days.
  def window(range = "90d")
    Progress::Window.new(range: range, today: Date.new(2026, 10, 28), first_activity: Date.new(2026, 10, 19))
  end

  def line(repo, number, values, rank: 0)
    described_class::Line.new(repo: "builder/#{repo}", name: repo, rank: rank, color_class: "os-project-#{rank + 1}", number: number, values: values,
                              total: values.sum)
  end

  def chart(lines, numbers: [ commits, visits ], range: "90d", **options)
    described_class.new(window: window(range), lines: lines, numbers: numbers, builder: true, **options)
  end

  # Each path's highest vertex: every command's last pair.
  def tops(paths)
    paths.map { |d, *| vertices(d).map(&:last).min }
  end

  def vertices(d)
    d.scan(/[MLCS]([^MLCS]*)/).map { |(pairs)| pairs.split.last(2).map(&:to_f) }
  end

  it "draws a line per project and number, each carrying its colour and its number, every number on its own round axis, named on each gridline" do
    compare = chart([ line("app", customers, [ 3, 1 ]), line("app", visits, [ 0, 400 ]) ], numbers: [ customers, visits ])

    expect(compare.paths.map { |path| path[1..3] }).to eq([ [ "os-project-1", "visits", "builder/app" ], [ "os-project-1", "customers", "builder/app" ] ])
    expect(compare.paths.map(&:last)).to eq([ false, false ])
    expect(compare.ticks.map(&:value)).to eq([ nil, nil ])
    expect(compare.ticks.map(&:values)).to eq([ [ %w[customers 2], %w[visits 200] ], [ %w[customers 4], %w[visits 400] ] ])
    # Visits reach their top gridline, 400; customers stand at 3 of their 4.
    visits_top, customers_top = tops(compare.paths)
    expect(visits_top).to be < customers_top
    expect(compare.ticks.last.top).to eq((100.0 * visits_top / described_class::HEIGHT).round(2))
  end

  it "keeps a number's projects on one scale, so they still compare" do
    compare = chart([ line("app", customers, [ 3, 1 ]), line("lib", customers, [ 0, 1 ], rank: 1), line("app", visits, [ 0, 400 ]) ], numbers: [ customers, visits ])

    expect(tops(compare.paths.select { |path| path[2] == "customers" }).uniq.size).to eq(2)
  end

  describe "commits, drawn in bars" do
    # A part's rectangle as Bars draws it: [left, top, width, height].
    def rects(d)
      d.scan(/M([\d.-]+) ([\d.-]+)h([\d.-]+)v([\d.-]+)/).map { |pairs| pairs.map(&:to_f) }
    end

    it "stacks each project's part on those of the projects above it in the table, on an axis over the tallest stack, set in from the edges" do
      app = line("app", commits, [ 3, 1 ])
      lib = line("lib", commits, [ 2, 4 ], rank: 1)
      compare = chart([ lib, app ], numbers: [ commits ])

      expect(compare.paths.map { |path| path[1..] }).to eq([ [ "os-project-1", "commits", "builder/app", 0, true ], [ "os-project-2", "commits", "builder/lib", 0, true ] ])
      expect(compare.ticks.map(&:value)).to eq(%w[2 4 6])
      app_rects, lib_rects = compare.paths.map { |d, *| rects(d) }
      # Two weekly points, each in the middle of its half; a bar 30 wide.
      expect(app_rects.map { |left, *| left }).to eq([ 235.0, 735.0 ])
      expect(app_rects.map { |_, _, width| width }.uniq).to eq([ 30.0 ])
      # Each lib part starts where app's ends, a hairline over it.
      expect(lib_rects.first[1] + lib_rects.first[3] + ProgressChart::Bars::HAIRLINE).to be_within(0.02).of(app_rects.first[1])
      # Both stacks reach 5 of the axis' 6.
      expect(lib_rects.map { |_, top| top }.uniq.size).to eq(1)
      expect(compare.spot(0, lib)).to eq([ 25.0, (100.0 * lib_rects.first[1] / described_class::HEIGHT).round(2) ])
    end

    it "keeps the chart's foot for bars under lines, the tallest stack its full height, the lines above them on an axis of their own" do
      compare = chart([ line("app", commits, [ 3, 1 ]), line("app", visits, [ 0, 400 ]) ])
      bars, visits_line = compare.paths

      expect([ compare.indexed?, compare.base ]).to eq([ false, 196.0 ])
      expect(compare.ticks.map(&:value)).to eq(%w[200 400])
      expect(compare.ticks.map(&:values).flatten).to be_empty
      expect(rects(bars.first).first[1]).to be_within(0.01).of(280 * (1 - described_class::FOOT))
      expect(vertices(visits_line.first).map(&:last).max).to eq(196.0)
      expect(compare.ticks.last.top).to eq((100.0 * vertices(visits_line.first).map(&:last).min / described_class::HEIGHT).round(2))
    end

    it "gives no part to a point a project has nothing at" do
      compare = chart([ line("app", commits, [ 0, 2 ]) ], numbers: [ commits ])

      expect(rects(compare.paths.sole.first).size).to eq(1)
    end
  end

  it "keeps the real numbers in the tooltip, a row per project and a column per number, a dash where a project counts none" do
    compare = chart([ line("app", commits, [ 3, 1 ]), line("app", visits, [ 0, 1400 ]), line("lib", commits, [ 0, 2 ], rank: 1) ])

    expect(compare.lined.map(&:key)).to eq(%w[commits visits])
    expect(compare.columns.last.rows.map { |row| [ row.name, row.values ] }).to eq([ [ "app", %w[1 1,400] ], [ "lib", %w[2 –] ] ])
    expect(compare.columns.first.rows.map(&:name)).to eq([ "app" ])
    expect(compare.columns.first.title).to eq("Week of Oct 19–25")
  end

  describe "a number that sits beside another" do
    let(:visitors) { Progress::Numbers.find("site_visitors") }

    it "shows in the tooltip right after it, a dash for a project that does not show it, and in no line, peak or word of the note" do
      lined = [ line("app", commits, [ 3, 1 ]), line("app", visits, [ 0, 400 ]), line("lib", visits, [ 0, 90 ], rank: 1) ]
      compare = chart(lined, beside: [ line("app", visitors, [ 0, 120 ]) ])

      expect([ compare.lined.map(&:key), compare.tips.map(&:key) ]).to eq([ %w[commits visits], %w[commits visits site_visitors] ])
      expect(compare.columns.last.rows.map { |row| [ row.name, row.values ] }).to eq([ [ "app", %w[1 400 120] ], [ "lib", %w[– 90 –] ] ])
      expect(compare.paths.map { |path| path[2] }.uniq).to eq(%w[commits visits])
      expect(compare.paths).to eq(chart(lined).paths)
      expect([ compare.note, compare.aria_label ].join).not_to include("visitors")
    end

    it "leaves a number drawn alone on its own axis, as if nothing sat beside it" do
      alone = chart([ line("app", visits, [ 0, 400 ]) ], numbers: [ visits ])
      compare = chart([ line("app", visits, [ 0, 400 ]) ], numbers: [ visits ], beside: [ line("app", visitors, [ 0, 900 ]) ])

      expect([ compare.indexed?, compare.ticks, compare.paths, compare.note ]).to eq([ false, alone.ticks, alone.paths, alone.note ])
      expect(compare.columns.last.rows.sole.values).to eq(%w[400 900])
    end

    it "leaves its column out of the tooltip while no project with lines shows it" do
      quiet = described_class::Line.new(repo: "builder/quiet", name: "quiet", rank: 10, color_class: nil, number: visits, values: [ 0, 90 ], total: 90)
      quiet_visitors = described_class::Line.new(repo: "builder/quiet", name: "quiet", rank: 10, color_class: nil, number: visitors, values: [ 0, 30 ], total: 30)
      compare = chart([ line("app", visits, [ 0, 400 ]), quiet ], numbers: [ visits ], beside: [ quiet_visitors ])

      expect(compare.tips.map(&:key)).to eq(%w[visits])
      expect(compare.columns.last.rows.sole.values).to eq(%w[400])
    end

    it "is averaged to a tenth with the number it sits beside" do
      compare = chart([ line("app", visits, [ 0, 0, 0, 0, 0, 0, 0, 0, 2.5, 12.4 ]) ], numbers: [ visits ], range: "30d", average: true,
                                                                                    beside: [ line("app", visitors, [ 0, 0, 0, 0, 0, 0, 0, 0, 1, 3.14 ]) ])

      expect(compare.columns.last.rows.sole.values).to eq(%w[12.4 3.1])
    end
  end

  it "has no note while every number drawn has a line, and tells a screen reader each is on its own scale" do
    compare = chart([ line("app", customers, [ 3, 1 ]), line("app", visits, [ 0, 400 ]) ], numbers: [ visits, customers ])

    expect(compare.note).to be_nil
    expect(compare.aria_label).to eq("Paying customers and site visits per week by project, each on its own scale, last 90 days")
    expect(chart([ line("app", commits, [ 3, 1 ]), line("app", visits, [ 0, 400 ]) ]).aria_label).to eq("Commits and site visits per week by project, last 90 days")
    expect(chart([ line("app", commits, [ 3, 1 ]) ], numbers: [ commits ]).note).to be_nil
  end

  it "draws one number on its own axis, and says which numbers drawn have no line, and why" do
    quiet = chart([ line("app", commits, [ 3, 1 ]), line("app", visits, [ 0, 0 ]) ])
    expect(quiet.indexed?).to be(false)
    expect(quiet.ticks.map(&:value)).to eq(%w[2 4])
    expect(quiet.note).to eq("No site visits in the last 90 days.")

    missing = chart([ line("app", commits, [ 3, 1 ]) ], lone: true)
    expect(missing.note).to eq("None of the projects in view counts site visits.")
  end

  it "starts a line on its start, and sends the point it starts on" do
    late = described_class::Line.new(repo: "builder/app", name: "app", rank: 0, color_class: "os-project-1", number: visits, values: [ 0, 0, 3 ], total: 3, start: 1)

    d, _, _, _, start = chart([ late ], numbers: [ visits ]).paths.first

    expect(vertices(d).size).to eq(2)
    expect(start).to eq(1)
  end

  it "leaves out a project with no colour: no line, no row in the tooltip and no part in the scale" do
    quiet = described_class::Line.new(repo: "builder/quiet", name: "quiet", rank: 10, color_class: nil, number: commits, values: [ 0, 90 ], total: 90)
    compare = chart([ line("app", commits, [ 3, 1 ]), quiet ], numbers: [ commits ])

    expect(compare.paths.map { |path| path[3] }).to eq([ "builder/app" ])
    expect(compare.columns.last.rows.map(&:name)).to eq([ "app" ])
    expect(compare.ticks.map(&:value)).to eq(%w[2 4])
  end

  it "says which numbers drawn only projects with no colour count" do
    quiet = described_class::Line.new(repo: "builder/quiet", name: "quiet", rank: 10, color_class: nil, number: visits, values: [ 0, 90 ], total: 90)

    expect(chart([ line("app", commits, [ 3, 1 ]), quiet ]).note)
      .to eq("Only projects past the tenth count site visits, and the chart draws ten projects at most.")
  end

  it "averages the 30-day view to a tenth, its tooltip saying so" do
    compare = chart([ line("app", visits, [ 0, 0, 0, 0, 0, 0, 0, 0, 0.5, 1.5 ]) ], numbers: [ visits ], range: "30d", average: true)

    expect(compare.note).to be_nil
    expect(compare.aria_label).to eq("7-day average of site visits per day by project, last 30 days")
    expect(compare.ticks.map(&:value)).to eq([ "0.5", "1", "1.5" ])
    expect(compare.columns.last).to have_attributes(title: "Wed, Oct 28 · 7-day average")
    expect(compare.columns.last.rows.sole.values).to eq([ "1.5" ])
  end

  it "words a chart of pages by page, as analytics draws it, the builder's own page first in the tooltip" do
    views = Progress::Numbers.find("views")
    own = described_class::Line.new(repo: "page", name: "Your page", rank: nil, color_class: "os-project-none", number: views, values: [ 0, 5 ], total: 5)
    expect(chart([ line("app", views, [ 0, 2 ]), own ], numbers: [ views ], per: "page").columns.last.rows.map(&:name)).to eq([ "Your page", "app" ])

    compare = chart([ line("app", commits, [ 3, 1 ]) ], per: "page")

    expect(compare.note).to eq("None of the pages in view counts site visits.")
    expect(compare.aria_label).to eq("Commits per week by page, last 90 days")
    expect(chart([], numbers: [], per: "page").note).to eq("No page here shows a number yet.")
  end

  it "says none of it to a visitor" do
    expect(chart([ line("app", commits, [ 3, 1 ]), line("app", visits, [ 0, 0 ]) ], builder: false).note).to be_nil
    expect(chart([ line("app", commits, [ 0, 0 ]) ], numbers: [ commits ], builder: false).note).to be_nil
    expect(chart([], numbers: [], builder: false).note).to be_nil
  end

  it "says when nothing is drawn, or nothing is in the window" do
    expect(chart([], numbers: []).note).to eq("No project here shows a number yet.")
    expect(chart([], numbers: [], lone: true).note).to eq("This project shows no numbers yet.")
    expect(chart([], numbers: []).aria_label).to eq("Nothing to chart, last 90 days")
    expect(chart([ line("app", commits, [ 0, 0 ]) ], numbers: [ commits ]).note).to eq("No commits in the last 90 days.")
    expect(chart([ line("app", commits, [ 0, 0 ]) ], numbers: [ commits ]).paths).to be_empty
  end

  it "draws no gridlines without a line, so an empty chart suggests no scale" do
    expect(chart([ line("app", commits, [ 0, 0 ]) ], numbers: [ commits ]).ticks).to be_empty
    expect(chart([], numbers: [ visits ], range: "30d", average: true).ticks).to be_empty
    expect(chart([], numbers: []).ticks).to be_empty
  end
end
