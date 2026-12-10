// The chart filter's own rules in the browser, as the canvas boards drew
// them (chartkit.js): which line each drawn number takes, what a toggle's
// click does, the addresses of a view, where a line stands at a point,
// where the tooltip sits, and how many toggles fit a row. Every number and
// colour comes from the server; this only arranges what it sent.

export const MAX_DRAWN = 3
// A number's line by its place in the line order: solid, dotted, dashed.
export const LINE_DASHES = ["", "2 9", "14 10"]
// The same three as a toggle's, a column's or the tooltip's sample.
export const KEY_DASHES = ["", "0.1 5.5", "7 4.5"]
// The line of a number drawn in bars, whose sample is bars too, and those
// numbers (Progress::Numbers::BARS).
export const BARS = -1
export const BAR_NUMBERS = ["commits"]
// The chart's box, as ProgressChart::Compare draws in it.
const HEIGHT = 280

// The line each drawn number takes, 0 to 2, by its key, or BARS for one
// drawn in bars, which comes first in the line order.
export type Lines = Record<string, number>

// The lines of the numbers drawn, in line order: those in lines numbered
// among themselves.
export function linesFrom(drawn: string[]): Lines {
  let next = 0
  return Object.fromEntries(drawn.slice(0, MAX_DRAWN).map((key) => [key, BAR_NUMBERS.includes(key) ? BARS : next++]))
}

// The lines once the server says which numbers it drew: each keeps its own,
// a new one takes the first free line, and one it no longer draws leaves.
export function reconcile(lines: Lines, drawn: string[]): Lines {
  const kept: Lines = {}
  drawn.forEach((key) => {
    const line = lines[key]
    if (line !== undefined) kept[key] = line
  })
  drawn.forEach((key) => {
    if (kept[key] === undefined) kept[key] = freeLine(kept, key)
  })
  return kept
}

// The first line no other number in lines wears; bars for one drawn in bars.
function freeLine(lines: Lines, key: string): number {
  if (BAR_NUMBERS.includes(key)) return BARS
  const used = Object.values(lines)
  return [0, 1, 2].find((line) => !used.includes(line)) ?? 0
}

// The lines of the numbers among some keys: what a page can draw of the
// numbers asked for.
export function within(lines: Lines, keys: string[]): Lines {
  return Object.fromEntries(Object.entries(lines).filter(([key]) => keys.includes(key)))
}

// The numbers drawn, in line order.
export function lineOrder(lines: Lines): string[] {
  return Object.entries(lines).sort(([, a], [, b]) => a - b).map(([key]) => key)
}

// The line a number wears: bars for one drawn in bars; its own while the
// chart compares numbers in lines; drawn alone in lines, it is solid on its
// own axis.
export function lineOf(lines: Lines, key: string, indexed: boolean): number {
  if (BAR_NUMBERS.includes(key)) return BARS
  return indexed ? lines[key] ?? 0 : 0
}

// The numbers drawn once a builder's page's pill is clicked, as the
// landing's sample draws them (ChartFilterHelper#chart_show_picked): one in
// bars alone, or one in lines over the bars of any the page has in bars.
export function pickedShow(keys: string[], key: string): string[] {
  if (BAR_NUMBERS.includes(key)) return [key]
  return [...keys.filter((each) => BAR_NUMBERS.includes(each)), key]
}

// The number a builder's page reads out big: the first drawn in lines, else
// the first drawn (ChartFilterHelper#chart_read_number).
export function readKey(lines: Lines): string | undefined {
  const order = lineOrder(lines)
  return order.find((key) => !BAR_NUMBERS.includes(key)) ?? order[0]
}

// What a toggle's click does: the lines after it, or what the chart says
// instead. The last number drawn stays, and three is the most.
export function toggled(lines: Lines, key: string, word: string): { lines: Lines } | { notice: string } {
  if (lines[key] !== undefined) {
    if (Object.keys(lines).length === 1) return { notice: "The chart keeps at least one number." }
    return { lines: Object.fromEntries(Object.entries(lines).filter(([each]) => each !== key)) }
  }
  if (Object.keys(lines).length >= MAX_DRAWN) return { notice: `The chart draws three numbers at most. Switch one off to draw ${word}.` }
  return { lines: { ...lines, [key]: freeLine(lines, key) } }
}

// The rows in view once a row's box is clicked, none for all of them; null
// when the last one in view would go. projects: the rows in view, none for
// all; all: every row with a box, in the table's order.
export function boxed(key: string, projects: string[], all: string[]): string[] | null {
  const inView = projects.length > 0 ? projects : all
  const after = inView.includes(key) ? inView.filter((each) => each !== key) : all.filter((each) => inView.includes(each) || each === key)
  if (after.length === 0) return null
  return after.length === all.length ? [] : after
}

// Where a line stands at each point from its start, in percent from the
// chart's top, read from the path the server drew (ProgressChart::Curve):
// one vertex per point, each command's last pair.
export function pathTops(d: string, height = HEIGHT): number[] {
  return [...d.matchAll(/[MLCS]([^MLCS]*)/g)].flatMap((match) => {
    const y = Number(match[1]?.trim().split(/\s+/).at(-1))
    return Number.isFinite(y) ? [(100 * y) / height] : []
  })
}

// Where a path ends, in percent from the chart's left and top: its last
// pair, which bars set half a step in from the chart's edge.
export function pathEnd(d: string, width: number, height = HEIGHT): { left: number; top: number } | undefined {
  const numbers = d.match(/-?[\d.]+/g) ?? []
  if (numbers.length < 2) return undefined
  return { left: (100 * Number(numbers.at(-2))) / width, top: (100 * Number(numbers.at(-1))) / height }
}

// The ground under a line: its path, closed down to its foot, the chart's
// or, over bars, the lines' own (base).
export function groundOf(d: string, height = HEIGHT): string {
  const numbers = d.match(/-?[\d.]+/g) ?? []
  if (numbers.length < 2) return ""
  return `${d} L${numbers.at(-2)} ${height} L${numbers[0]} ${height} Z`
}

// Where the tooltip's box starts, in pixels from the chart's left, for a
// point at x percent of a chart span pixels wide: beside the point, on its
// roomier side, while the box fits there; else against the chart's nearer
// edge, so it never runs past the chart, nor off a phone's screen.
export function tipLeft(x: number, width: number, span: number, gap = 14, edge = 4): number {
  const at = (x / 100) * span
  const beside = x > 50 ? at - gap - width : at + gap
  return Math.round(Math.max(edge, Math.min(beside, span - width - edge)))
}

// A group of toggles as the row measures it: its label's width (0 for a
// row without groups) and each toggle's.
export type Measured = { label: number; toggles: number[] }

// How many toggles fit a row of a width, in as many lines as it may take
// (one on a wide screen; on a phone the toggles wrap); when not all of them
// do, the "+ n more" button takes its place after them. The row wraps as
// flex-wrap does: a group, or in a row without groups a toggle, that does
// not fit beside the last starts a line. Groups fold whole, so a group never
// splits across the rows, unless not even the first one fits: then its
// toggles fit one line one by one. gap: between toggles, and after a
// group's label; groupGap: between groups, and before the button.
export function fitting(groups: Measured[], more: number, width: number, gap: number, groupGap = gap, lines = 1): number {
  const labelled = groups.some((group) => group.label > 0)
  const span = (group: Measured) => (group.label ? group.label + gap : 0) + sum(group.toggles) + gap * Math.max(0, group.toggles.length - 1)
  const items = labelled ? groups.map(span) : groups.flatMap((group) => group.toggles)
  const step = labelled ? groupGap : gap
  const count = sum(groups.map((group) => group.toggles.length))
  if (linesFor(items, width, step) <= lines) return count
  let whole = 0
  while (whole < items.length && linesFor([...items.slice(0, whole + 1), more], width, step) <= lines) whole += 1
  if (!labelled) return Math.max(1, whole)
  if (whole > 0) return sum(groups.slice(0, whole).map((group) => group.toggles.length))
  const first = groups[0]
  let used = more + groupGap + (first?.label ? first.label + gap : 0) - gap
  let fit = 0
  for (const each of first?.toggles ?? []) {
    if (used + gap + each > width) break
    used += gap + each
    fit += 1
  }
  return Math.max(1, fit)
}

// The lines some items take in a row of a width, each gap apart, as
// flex-wrap places them; Infinity when one is wider than the row.
function linesFor(items: number[], width: number, gap: number): number {
  let lines = 0
  let used = 0
  for (const item of items) {
    if (item > width) return Infinity
    if (lines > 0 && used + gap + item <= width) {
      used += gap + item
    } else {
      lines += 1
      used = item
    }
  }
  return lines
}

function sum(values: number[]): number {
  return values.reduce((total, each) => total + each, 0)
}

// A view as the page's URL and the API's name it.
export type Place = { range: string; show: string[]; projects: string[] }

// The params a page's URL names its view by: the window (or the days its
// form sent without the script, from and to), the numbers and the projects.
export const OWN_PARAMS = ["range", "show", "projects", "from", "to"]

// The API's address for a view: the endpoint's own params, then the window,
// the numbers (in the pages' order, since the view is the same in any) and
// the projects in view.
export function apiUrl(endpoint: string, place: Place, order: string[]): string {
  const [path, own = ""] = endpoint.split("?")
  const query = new URLSearchParams(own)
  query.set("range", place.range)
  query.set("show", [...place.show].sort((a, b) => rank(order, a) - rank(order, b)).join(","))
  if (place.projects.length) query.set("projects", place.projects.join(","))
  return `${path}?${query.toString()}`
}

function rank(order: string[], key: string): number {
  const at = order.indexOf(key)
  return at === -1 ? order.length : at
}

// The page's own address for a view: its other params stay (the
// dashboard's entry filters, a linked entry), and the window, the numbers in
// line order and the projects stay out at the page's defaults; the days the
// form sent go, as the range names them now. projects:
// whether the page's URL names the rows in view; dropped: the old params it
// drops, as the view's own now name what they named (a builder's page's
// repo[], analytics' pages[] and metric).
export function pageUrl(href: string, place: Place, defaults: { range: string; show: string[] }, own: { projects: boolean; dropped: string[] }): string {
  const url = new URL(href)
  const query = url.searchParams
  ;[...OWN_PARAMS, ...own.dropped].forEach((key) => query.delete(key))
  if (place.range !== defaults.range) query.set("range", place.range)
  if (place.show.join(",") !== defaults.show.join(",")) query.set("show", place.show.join(","))
  if (own.projects && place.projects.length) query.set("projects", place.projects.join(","))
  return written(url)
}

// An address as a page's URL writes it: its path, its query with its commas
// and slashes plain, and its hash.
export function written(url: URL): string {
  const search = url.searchParams.toString().replace(/%2C/gi, ",").replace(/%2F/gi, "/")
  return `${url.pathname}${search ? `?${search}` : ""}${url.hash}`
}
