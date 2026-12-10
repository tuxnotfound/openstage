// The landing's sample stage (SampleIsland): four made-up projects over 62
// weeks, a point a week from day 1 to day 428, and where each part of its
// chart stands in a box of a given size. The page labels it a sample.

export const WEEKS = 62
const LAST_DAY = 428

export type StateId = "visits" | "mrr" | "posts" | "launches" | "commits"
type Counted = "visits" | "mrr" | "commits"
type Point = [number, number]

// A launch, marked on its week; level: how high its pennant flies, in
// steps; left: its words on the pole's left, clear of what is to its right.
export type Flag = { week: number; text: string; level: number; left?: boolean }

// read: what its name says beside its line's end, by what the chart counts.
export type Project = {
  name: string
  colorClass: string
  from: number
  visits: number[]
  mrr: number[]
  commits: number[]
  flags: Flag[]
  read: Partial<Record<Counted, string>>
}

// The same sample on every visit: a seeded generator (mulberry32).
function seeded(seed: number): () => number {
  let state = seed
  return () => {
    state = (state + 0x6d2b79f5) | 0
    let t = Math.imul(state ^ (state >>> 15), 1 | state)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

const sig = (x: number) => 1 / (1 + Math.exp(-x))
const bump = (w: number, at: number, high: number, wide: number) => high * Math.exp(-((w - at) ** 2) / (2 * wide * wide))
const weeks = (make: (w: number) => number) => Array.from({ length: WEEKS }, (_, w) => Math.max(0, make(w)))
const sum = (values: number[]) => values.reduce((total, each) => total + each, 0)
// The last four weeks add up to the number its name shows.
const endAt = (values: number[], total: number) => {
  const got = sum(values.slice(-4))
  return got ? values.map((value) => (value * total) / got) : values
}
// Its last weeks set by hand, so its name's number adds up.
const lastWeeks = (list: number[]) => (value: number, w: number) => list[w - (WEEKS - list.length)] ?? value
const none = () => 0

export function sampleProjects(): Project[] {
  const rnd = seeded(20261210)
  const trailnote: Project = {
    name: "trailnote", colorClass: "os-project-1", from: 0,
    visits: endAt(weeks((w) => (24 + 1080 * sig((w - 47) / 5.2) + bump(w, 14, 300, 1.15) + bump(w, 41, 430, 1.4)) * (1 + (rnd() - 0.5) * 0.14)), 4380),
    mrr: weeks((w) => {
      if (w < 17) return 0
      if (w === WEEKS - 1) return 1860
      const share = w < 41 ? 0.36 * ((w - 17) / 24) ** 1.25 : 0.5 + 0.5 * ((w - 41) / 20) ** 0.85
      return Math.round((1860 * share) / 20) * 20
    }),
    commits: weeks((w) => Math.round(17 + 9 * Math.sin(w / 3.1) + rnd() * 9 + bump(w, 13, 12, 1.5) + bump(w, 40, 10, 2))).map(lastWeeks([27, 29, 26, 14])),
    flags: [{ week: 14, text: "Public launch", level: 0, left: true }, { week: 17, text: "First paying customer", level: 1 }, { week: 41, text: "Teams plan", level: 0 }],
    read: { visits: "4,380", mrr: "$1,860", commits: "96" },
  }
  const kiln: Project = {
    name: "kiln", colorClass: "os-project-2", from: 9,
    visits: endAt(weeks((w) => (w < 9 ? 0 : (30 + 200 * sig((w - 38) / 7) + bump(w, 23, 250, 1.05)) * (1 + (rnd() - 0.5) * 0.18))), 912),
    mrr: weeks((w) => (w < 30 ? 0 : Math.min(120, 20 * Math.floor(1 + (w - 30) / 5.3)))),
    commits: weeks((w) => (w < 9 ? 0 : Math.round(3 + rnd() * 6 + bump(w, 22, 8, 1.5)))).map(lastWeeks([6, 5, 7, 4])),
    flags: [{ week: 23, text: "v1.0", level: 0 }],
    read: { visits: "912", mrr: "$120", commits: "22" },
  }
  const pocketfare: Project = {
    name: "pocketfare", colorClass: "os-project-3", from: 55,
    visits: weeks((w) => [60, 110, 170, 215, 245, 275, 305][w - 55] ?? 0),
    mrr: weeks(none),
    commits: weeks((w) => [12, 17, 21, 19, 22, 18, 22][w - 55] ?? 0),
    flags: [{ week: 58, text: "Beta opens", level: 1, left: true }],
    read: { visits: "1,040", commits: "81" },
  }
  const dustjacket: Project = {
    name: "dustjacket", colorClass: "os-project-4", from: 3,
    visits: weeks((w) => (w < 3 ? 0 : w <= 16 ? 28 + rnd() * 27 : Math.max(3, 40 * Math.exp(-(w - 16) / 5)))),
    mrr: weeks(none),
    commits: weeks((w) => (w < 3 ? 0 : w <= 15 ? Math.round(9 + rnd() * 13) : [5, 3, 1][w - 16] ?? 0)),
    flags: [],
    read: { visits: "12" },
  }
  return [trailnote, kiln, pocketfare, dustjacket]
}

// A line through points as the app's charts draw it (ProgressChart::Curve):
// a cubic curve between each two, never bending past either's height.
export function curve(points: Point[]): string {
  const [first] = points
  if (!first) return ""
  const slopes = points.slice(1).map(([x1, y1], i) => {
    const [x0, y0] = points[i] ?? first
    return (y1 - y0) / (x1 - x0)
  })
  const tangents = points.map((_, i) => {
    const before = slopes[i - 1]
    const after = slopes[i]
    if (before === undefined) return after ?? 0
    if (after === undefined) return before
    if (before * after <= 0) return 0
    return (before > 0 ? 2 : -2) * Math.min(Math.abs(before), Math.abs(after), Math.abs(before + after) / 4)
  })
  let d = `M${f(first[0])} ${f(first[1])}`
  points.slice(1).forEach(([x, y], i) => {
    const [x0, y0] = points[i] ?? first
    const third = (x - x0) / 3
    d += ` C${f(x0 + third)} ${f(y0 + (tangents[i] ?? 0) * third)} ${f(x - third)} ${f(y - (tangents[i + 1] ?? 0) * third)} ${f(x)} ${f(y)}`
  })
  return d
}

const f = (value: number) => String(Math.round(value * 10) / 10)

export type Box = { width: number; height: number; stacked: boolean }
type Shape = { colorClass: string; d: string; ground: string; end: Point }
export type Geometry = ReturnType<typeof layout>

// Where everything stands in the chart's box: the lines between the pitch's
// room at the top and the commits' bars at the foot; on a wide screen, room
// at the right for each name beside its line's end.
export function layout(projects: Project[], { width, height, stacked }: Box) {
  const x0 = stacked ? 16 : 52
  const x1 = stacked ? width - 16 : width - 232
  const barsFoot = height - (stacked ? 34 : 52)
  const barsHigh = stacked ? 34 : 56
  const base = barsFoot - barsHigh - 14
  const top = stacked ? 16 : Math.min(318, height * 0.4)
  const x = (w: number) => x0 + (w / (WEEKS - 1)) * (x1 - x0)
  const maxVisits = Math.max(...projects.flatMap((project) => project.visits))
  const maxMrr = Math.max(...projects.flatMap((project) => project.mrr))
  const yVisits = (value: number) => base - (value / maxVisits) * (base - top)
  const yMrr = (value: number) => base - (value / maxMrr) * (base - top)
  const wide = Math.max(2, ((x1 - x0) / (WEEKS - 1)) * 0.62)

  const totals = Array.from({ length: WEEKS }, (_, w) => sum(projects.map((project) => project.commits[w] ?? 0)))
  const maxWeek = Math.max(...totals)
  const bars = totals.flatMap((_, w) => {
    let foot = barsFoot
    return projects.flatMap((project) => {
      const tall = ((project.commits[w] ?? 0) / maxWeek) * barsHigh
      if (tall <= 0) return []
      foot -= tall
      return [{ colorClass: project.colorClass, x: x(w) - wide / 2, y: foot, width: wide, height: Math.max(1, tall - 0.8) }]
    })
  })

  const visits: Shape[] = projects.map((project) => {
    const points: Point[] = project.visits.slice(project.from).map((value, i) => [x(project.from + i), yVisits(value)])
    const d = curve(points)
    const end = points.at(-1) ?? [x1, base]
    return { colorClass: project.colorClass, d, ground: `${d} L${f(end[0])} ${base} L${f(points[0]?.[0] ?? x0)} ${base} Z`, end }
  })

  // MRR moves in steps: a project's line from the week before its first
  // paying customer.
  const mrr: Shape[] = projects.flatMap((project) => {
    const first = project.mrr.findIndex((value) => value > 0)
    if (first < 0) return []
    let d = `M${f(x(first - 1))} ${base}`
    for (let w = first; w < WEEKS; w++) d += ` H${f(x(w))} V${f(yMrr(project.mrr[w] ?? 0))}`
    const end: Point = [x(WEEKS - 1), yMrr(project.mrr[WEEKS - 1] ?? 0)]
    return [{ colorClass: project.colorClass, d, ground: `${d} V${base} Z`, end }]
  })

  const days = [
    { left: x(0), text: "Day 1", kind: "first" },
    ...(stacked ? [] : [100, 200, 300].map((day) => ({ left: x((day - 1) / 7), text: `Day ${day}`, kind: "" }))),
    { left: x(WEEKS - 1), text: `Day ${LAST_DAY}, today`, kind: "last" },
  ]

  const flags = projects.flatMap((project) => project.flags.map((flag) => {
    const head = base - (stacked ? 34 : 62) - flag.level * (stacked ? 26 : 34)
    return { ...flag, colorClass: project.colorClass, left: x(flag.week), top: head, height: barsFoot - barsHigh - 4 - head, onLeft: !!flag.left }
  }))

  // The week a draft is made from, ringed while the headline says posts.
  const ring = { x: x(WEEKS - 1) - wide / 2 - 5, y: barsFoot - barsHigh - 6, width: wide + 10, height: barsHigh + 12 }
  // The draft's card, above the bars and left of the names, on a wide screen.
  const card = stacked ? null : { right: width - x1 + 26, bottom: height - (barsFoot - barsHigh) + 22 }

  return { width, height, x, base, barsFoot, yVisits, yMrr, bars, visits, mrr, days, flags, ring, card, ends: x(WEEKS - 1) + 16 }
}

// Each project's name at its line's end, with what it counts now: dim when
// it counts none of it, gone from an MRR chart it has no line on. Names too
// close move apart, and none sits under the lines' foot.
export function ends(projects: Project[], geometry: Pick<Geometry, "base" | "yVisits" | "yMrr">, state: StateId) {
  const counted: Counted | null = state === "visits" || state === "mrr" || state === "commits" ? state : null
  const rows = projects.map((project) => {
    const mrr = project.mrr.at(-1) ?? 0
    const y = state === "mrr" && mrr > 0 ? geometry.yMrr(mrr) : geometry.yVisits(project.visits.at(-1) ?? 0)
    const text = counted ? project.read[counted] ?? "" : ""
    return { y, text, off: !!counted && !text, gone: state === "mrr" && !project.read.mrr }
  })
  const order = rows.map((row, i) => ({ row, i })).sort((a, b) => a.row.y - b.row.y).map(({ row }) => row)
  order.forEach((row, n) => {
    const above = order[n - 1]
    if (above) row.y = Math.max(row.y, above.y + 26)
  })
  const lowest = order.at(-1)
  if (lowest && lowest.y > geometry.base + 4) {
    order.forEach((row, n) => { row.y = Math.min(row.y, geometry.base + 4 - (order.length - 1 - n) * 26) })
  }
  return rows
}
