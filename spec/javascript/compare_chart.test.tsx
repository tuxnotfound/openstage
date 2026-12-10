import { renderToStaticMarkup } from "react-dom/server"
import { describe, expect, test } from "vitest"
import CompareChart, { Tip, type ProjectNumber } from "../../app/javascript/charts/filter/CompareChart"
import LineKey from "../../app/javascript/charts/filter/LineKey"
import { BARS } from "../../app/javascript/charts/filter/lines"
import type { ChartMark, CompareChartView } from "../../app/javascript/charts/types"

// A point of a chart that draws site visits alone, as the server sends it
// (CompareChartSerializer): each project's site visitors beside its site
// visits where it shows them, a dash where it does not.
const tips = [{ key: "visits", label: "Site visits", line: true }, { key: "site_visitors", label: "Site visitors", line: false }]
const column = {
  left: 90, width: 10, mark: 50, title: "Wed, Oct 28 · 7-day average",
  rows: [{ key: "me/app", name: "app", colorClass: "os-project-1", values: ["12.4", "3.1"] }, { key: "me/lib", name: "lib", colorClass: "os-project-2", values: ["2.0", "–"] }],
}
const chart = (view: Partial<CompareChartView> = {}): CompareChartView => ({
  paths: [], base: 280, ticks: [], columns: [column], tips, axis: [], marks: [], ariaLabel: "", note: null, none: "Nothing this day", indexed: false, today: true, ...view,
})

function tip(view: CompareChartView, hidden?: (each: ProjectNumber) => boolean): string {
  return renderToStaticMarkup(<Tip chart={view} column={view.columns[0] ?? column} lines={{ visits: 0 }} x={95} hidden={hidden} marks={view.marks} />)
}

// Each head as [its name, whether it wears its line's sample, whether its
// name shows on a phone].
function heads(html: string): [string, boolean, boolean][] {
  return [...html.matchAll(/<span class="inline-flex[^"]*">(<svg[^]*?<\/svg>)?<span( class="max-md:sr-only")?>([^<]*)<\/span><\/span>/g)]
    .map(([, sample, phoneless, name = ""]) => [name, sample !== undefined, phoneless === undefined])
}

// Every value, row by row.
function values(html: string): string[] {
  return [...html.matchAll(/tabular-nums">([^<]*)<\/span>/g)].map(([, value = ""]) => value)
}

describe("the chart's tooltip", () => {
  test("heads a column per tip: a number drawn with its line's sample, and the number beside it by its name alone, on a phone too", () => {
    const html = tip(chart())

    expect(heads(html)).toEqual([["Site visits", true, false], ["Site visitors", false, true]])
    expect(html).toContain("repeat(2, max-content)")
    expect(values(html)).toEqual(["12.4", "3.1", "2.0", "–"])
  })

  // From md up, three numbers drawn and one beside them head four columns of
  // about 290px together, which a 360px box left no room to name a project.
  test("grows to 440px before its names give way, so four columns leave them room", () => {
    expect(tip(chart())).toContain("max-w-[min(440px,calc(100%-8px))]")
  })

  test("has no heads with one column", () => {
    const one = { ...column, rows: [{ key: "me/app", name: "app", colorClass: "os-project-1", values: ["3"] }] }
    const html = tip(chart({ columns: [one], tips: [{ key: "commits", label: "Commits", line: true }] }))

    expect(heads(html)).toEqual([])
    expect(html).not.toContain("Commits")
    expect(values(html)).toEqual(["3"])
  })

  test("blanks the value of a project's number that hidden names", () => {
    const html = tip(chart(), (each) => each.key === "me/app" && each.number === "site_visitors")

    expect(values(html)).toEqual(["12.4", "–", "2.0", "–"])
  })

  test("blanks too a project's value beside a number that hidden names, whose line is gone", () => {
    const html = tip(chart(), (each) => each.key === "me/app" && each.number === "visits")

    expect(values(html)).toEqual(["–", "–", "2.0", "–"])
  })
})

// What shipped and was published at a point (ProgressChart::Marks).
const mark = (view: Partial<ChartMark> = {}): ChartMark => ({
  key: "me/app", number: "visits", colorClass: "os-project-1", column: 0, left: 95, top: 40, badge: "shipped", label: "Shipped: Launch, Oct 28, and 1 more",
  entries: [{ id: 8, title: "Launch", badge: "shipped", kind: "Shipped", date: "Oct 28" }, { id: 7, title: "Beta notes", badge: "published", kind: "Published", date: "Oct 28" }],
  ...view,
})

describe("the tooltip at a point with marks", () => {
  test("names what shipped and was published there, newest first, above the projects' rows", () => {
    const html = tip(chart({ marks: [mark()] }))

    expect(html.indexOf(">Launch<")).toBeGreaterThan(-1)
    expect(html.indexOf(">Launch<")).toBeLessThan(html.indexOf(">Beta notes<"))
    expect(html.indexOf(">Beta notes<")).toBeLessThan(html.indexOf("app</span>"))
  })

  test("leaves out Nothing this day where entries are all the point has", () => {
    const empty = { ...column, rows: [] }

    expect(tip(chart({ columns: [empty], marks: [mark()] }))).not.toContain("Nothing this day")
    expect(tip(chart({ columns: [empty] }))).toContain("Nothing this day")
  })
})

describe("a chart with nothing to draw", () => {
  const drawn = (view: CompareChartView) => renderToStaticMarkup(<CompareChart chart={view} lines={{}} focus={null} />)

  test("draws no empty plot with nothing to say, as for a visitor", () => {
    expect(drawn(chart({ note: null }))).toBe("")
  })

  test("keeps the plot and its note for a builder", () => {
    const html = drawn(chart({ note: "No commits in the last 30 days." }))

    expect(html).toContain("os-chart")
    expect(html).toContain("No commits in the last 30 days.")
  })
})

describe("the gridlines' values", () => {
  const path = (number: string) => ({ d: "M0 100 L1000 0", colorClass: "os-project-1", number, key: "me/app", start: 0, bars: false })
  const labels = (html: string) => [...html.matchAll(/class="os-ylab[^"]*"[^>]*>(.*?)<\/div>/g)].map(([, inner = ""]) => inner)

  test("name one number's value on a chart of it alone", () => {
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [path("commits")], ticks: [{ value: "2", top: 50, values: [] }] })} lines={{ commits: 0 }} focus={null} />)

    expect(labels(html)).toEqual(["2"])
  })

  test("are gone from a builder's page, with their gridlines", () => {
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [path("commits")], ticks: [{ value: "2", top: 50, values: [] }] })} lines={{ commits: 0 }} focus={null} stage />)

    expect(labels(html)).toEqual([])
    expect(html).not.toContain("os-gridline")
    expect(html).toContain('class="os-chart stage')
  })

  test("name each number's value beside its line's sample on a chart that compares them, in its line style", () => {
    const ticks = [{ value: null, top: 50, values: [{ key: "mrr", label: "20" }, { key: "visits", label: "200" }] }]
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [path("mrr"), path("visits")], ticks, indexed: true })}
                                                    lines={{ mrr: 0, visits: 1 }} focus={null} />)

    const [label = ""] = labels(html)
    expect([...label.matchAll(/<\/svg>([^<]*)<\/span>/g)].map(([, value]) => value)).toEqual(["20", "200"])
    const dashes = [...label.matchAll(/<line [^>]*>/g)].map(([line]) => line.match(/stroke-dasharray="([^"]*)"/)?.[1] ?? null)
    expect(dashes).toEqual([null, "0.1 5.5"])
  })
})

describe("a line's ground and its end", () => {
  const path = (number: string, d = "M0 140 C333.33 140 666.67 70 1000 70") => ({ d, colorClass: "os-project-1", number, key: "me/app", start: 0, bars: false })
  const grounds = (html: string) => html.match(/ Z" fill="url\(#[^)]*os-project-1\)"/g)?.length ?? 0
  const ends = (html: string) => [...html.matchAll(/class="os-end [^"]*" style="left:[\d.]+%;top:([\d.]+)%/g)].map(([, top]) => Number(top))

  test("grounds a number's first line in its colour, and ends it on a dot while the chart runs to today", () => {
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [path("mrr"), path("visits")], indexed: true })}
                                                    lines={{ mrr: 0, visits: 1 }} focus={null} />)

    expect(grounds(html)).toBe(1)
    expect(html).toContain('class="os-ground os-project-1"')
    expect(ends(html)).toEqual([25])
  })

  test("pulses its dot and grounds it a little stronger on a builder's page", () => {
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [path("visits")] })} lines={{ visits: 0 }} focus={null} stage />)

    expect(html).toMatch(/class="os-end os-project-1 pulse /)
    expect(html).toContain('<stop offset="0" stop-opacity="0.3"')
  })

  test("ends with no dot on a window that ended before today, or on the chart's foot", () => {
    const past = renderToStaticMarkup(<CompareChart chart={chart({ paths: [path("visits")], today: false })} lines={{ visits: 0 }} focus={null} />)
    const idle = renderToStaticMarkup(<CompareChart chart={chart({ paths: [path("visits", "M0 140 C333.33 140 666.67 280 1000 280")] })} lines={{ visits: 0 }} focus={null} />)

    expect([ends(past), ends(idle)]).toEqual([[], []])
    expect(grounds(idle)).toBe(1)
  })
})

describe("bars", () => {
  const bar = { d: "M6.2 200h18.6v79.2h-18.6Z", colorClass: "os-project-2", number: "commits", key: "me/lib", start: 0, bars: true }
  const line = { d: "M16.67 140 C333.33 140 666.67 196 983.33 196", colorClass: "os-project-1", number: "visits", key: "me/app", start: 0, bars: false }
  const lines = { commits: BARS, visits: 0 }

  test("fill a project's part of each bar in its colour, under the lines, with no ground and no dot of their own", () => {
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [bar, line], base: 196.0 })} lines={lines} focus={null} />)

    expect(html).toContain(`d="${bar.d}" class="os-project-2 fill-(--project)`)
    expect(html.indexOf(bar.d)).toBeLessThan(html.indexOf(line.d))
    expect(html.match(/os-ground os-project-2/)).toBeNull()
    expect(html.match(/os-end os-project-2/)).toBeNull()
  })

  test("set a line's dot on its last point, half a bar in from the chart's edge", () => {
    const rising = { ...line, d: "M16.67 196 C333.33 196 666.67 140 983.33 140" }
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [bar, rising], base: 196.0 })} lines={lines} focus={null} />)

    expect(html).toMatch(/class="os-end os-project-1 [^"]*" style="left:98\.333\d*%;top:50%/)
  })

  test("leave the lines' ground on the lines' own foot, and no dot where a line ends on it", () => {
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [bar, line], base: 196.0 })} lines={lines} focus={null} />)

    expect(html).toContain(`d="${line.d} L983.33 196 L16.67 196 Z"`)
    expect(html).not.toContain("os-end")
  })

  test("fade with the other projects while one comes forward", () => {
    const html = renderToStaticMarkup(<CompareChart chart={chart({ paths: [bar, line], base: 196.0 })} lines={lines} focus={{ kind: "project", key: "me/app" }} />)

    expect(html).toMatch(/fill-\(--project\) transition-opacity duration-150" style="opacity:0.14"/)
  })

  test("stand back under the lines on a builder's page until their project comes forward, and stand whole alone", () => {
    const quiet = renderToStaticMarkup(<CompareChart chart={chart({ paths: [bar, line], base: 196.0 })} lines={lines} focus={null} stage />)
    const forward = renderToStaticMarkup(<CompareChart chart={chart({ paths: [bar, line], base: 196.0 })} lines={lines} focus={{ kind: "project", key: "me/lib" }} stage />)
    const alone = renderToStaticMarkup(<CompareChart chart={chart({ paths: [bar], base: 280 })} lines={{ commits: BARS }} focus={null} stage />)

    expect(quiet).toMatch(/fill-\(--project\) transition-opacity duration-150" style="opacity:0.42"/)
    expect(forward).toMatch(/fill-\(--project\) transition-opacity duration-150" style="opacity:1"/)
    expect(alone).toMatch(/fill-\(--project\) transition-opacity duration-150" style="opacity:1"/)
  })

  test("wear a sample of bars where a line wears its own", () => {
    const html = renderToStaticMarkup(<LineKey line={BARS} />)

    expect(html).toContain('fill="currentColor"')
    expect(html).not.toContain("<line")
  })
})
