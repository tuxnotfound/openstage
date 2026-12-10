import { renderToStaticMarkup } from "react-dom/server"
import { describe, expect, test } from "vitest"
import SampleIsland, { type SampleProps } from "../../app/javascript/charts/landing/SampleIsland"
import { WEEKS, curve, ends, layout, sampleProjects } from "../../app/javascript/charts/landing/sample"

const projects = sampleProjects()
const wide = layout(projects, { width: 1576, height: 808, stacked: false })

// Every command's last pair, the point it ends on, and every y it names.
const vertices = (d: string) => [...d.matchAll(/[MC]([^MC]*)/g)].map(([, pairs = ""]) => pairs.trim().split(/\s+/).slice(-2).map(Number))
const heights = (d: string) => [...d.matchAll(/(-?[\d.]+) (-?[\d.]+)/g)].map(([, , y]) => Number(y))

describe("the sample", () => {
  test("is the same on every visit, four projects over 62 weeks", () => {
    expect(sampleProjects()).toEqual(projects)
    expect(projects.map((project) => project.name)).toEqual(["trailnote", "kiln", "pocketfare", "dustjacket"])
    expect(projects.every((project) => [project.visits, project.mrr, project.commits].every((values) => values.length === WEEKS))).toBe(true)
  })

  // The names beside the lines say these numbers, so the lines must add up to them.
  test("adds up to what its names say: the last four weeks of visits, MRR today", () => {
    const lastFour = (values: number[]) => Math.round(values.slice(-4).reduce((total, each) => total + each, 0))
    expect(projects.map((project) => lastFour(project.visits))).toEqual([4380, 912, 1040, 12])
    expect(projects.map((project) => project.mrr.at(-1))).toEqual([1860, 120, 0, 0])
    expect(projects.map((project) => lastFour(project.commits))).toEqual([96, 22, 81, 0])
  })
})

describe("a line of the sample", () => {
  test("passes through every point, and never bends past one", () => {
    const points: [number, number][] = [[0, 280], [100, 20], [200, 280], [300, 280], [400, 100], [500, 90]]
    const d = curve(points)

    expect(vertices(d)).toEqual(points)
    expect(Math.min(...heights(d))).toBeGreaterThanOrEqual(20)
    expect(Math.max(...heights(d))).toBeLessThanOrEqual(280)
  })

  test("stays inside the chart, under the pitch's room and above the bars", () => {
    const all = [...wide.visits, ...wide.mrr].flatMap((shape) => heights(shape.d))
    expect(Math.max(...all)).toBeLessThanOrEqual(wide.base)
    expect(Math.min(...all)).toBeGreaterThanOrEqual(Math.min(318, 808 * 0.4) - 0.1)
  })
})

describe("the names at the lines' ends", () => {
  test("stand 26 px apart at least, none under the lines' foot", () => {
    for (const state of ["visits", "mrr", "posts", "launches", "commits"] as const) {
      const ys = ends(projects, wide, state).map((row) => row.y).sort((a, b) => a - b)
      ys.slice(1).forEach((y, i) => expect(y - (ys[i] ?? 0)).toBeGreaterThanOrEqual(26))
      expect(Math.max(...ys)).toBeLessThanOrEqual(wide.base + 4)
    }
  })

  test("say what the chart counts now, dim for none of it, gone from MRR without a line", () => {
    const mrr = ends(projects, wide, "mrr")
    expect(mrr.map((row) => [row.text, row.off, row.gone])).toEqual([["$1,860", false, false], ["$120", false, false], ["", true, true], ["", true, true]])
    expect(ends(projects, wide, "posts").map((row) => row.text)).toEqual(["", "", "", ""])
  })
})

describe("the island", () => {
  const props: SampleProps = {
    states: [
      { id: "visits", verb: "counts site visits", pill: "Site visits", short: "Visits", big: "6,344", what: "site visits, last 30 days" },
      { id: "mrr", verb: "tracks MRR", pill: "MRR", short: "MRR", big: "$1,980", what: "MRR from 81 paying customers" },
    ],
    draft: { project: "trailnote", when: "this week", commits: "14 commits", post: "Shipped GPX export.", ai: "AI wrote this from 14 commits to trailnote. Read it first.", buttons: ["Draft again", "Post to X"] },
    verbs: "hero-verbs",
  }

  test("starts on the first number, its pill pressed, and says it is a sample", () => {
    const html = renderToStaticMarkup(<SampleIsland {...props} />)

    expect(html).toContain('data-state="visits"')
    expect(html).toContain(">Sample stage<")
    expect([...html.matchAll(/aria-pressed="(true|false)"[^>]*>([^<]*)</g)].map(([, pressed, word]) => [pressed, word])).toEqual([["true", "Site visits"], ["false", "MRR"]])
  })

  test("words the draft as a real one, its commits in bold, its buttons none to press", () => {
    const html = renderToStaticMarkup(<SampleIsland {...props} />)

    expect(html).toContain("AI wrote this from <b>14 commits</b> to trailnote. Read it first.")
    expect(html).not.toMatch(/<button[^>]*>(Draft again|Post to X)</)
  })
})
