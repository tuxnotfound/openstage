import { renderToStaticMarkup } from "react-dom/server"
import { describe, expect, test } from "vitest"
import Readout from "../../app/javascript/charts/filter/Readout"
import type { NumberView } from "../../app/javascript/charts/types"

const number = (key: string, label: string, value: string, what: string, short = label): NumberView =>
  ({ key, label, short, word: label.toLowerCase(), group: "", value, what, split: [], change: null })
const commits = number("commits", "Commits", "283", "commits, last 30 days")
const visits = number("visits", "Site visits", "1,727", "site visits, last 30 days", "Visits")
const target = { go: () => {}, warm: () => {} }
const read = (numbers: NumberView[], lines: Record<string, number>) =>
  renderToStaticMarkup(<Readout numbers={numbers} lines={lines} pick={() => target} pills={<div id="window" />} />)

describe("a builder's page's readout", () => {
  test("reads out the number drawn in lines over the bars, its pill pressed, then the window", () => {
    const html = read([commits, visits], { commits: -1, visits: 0 })

    expect(html).toContain('<div class="os-hero-big os-num">1,727</div><div class="os-hero-what">site visits, last 30 days</div>')
    expect([...html.matchAll(/aria-pressed="(true|false)">([^]*?)<\/button>/g)].map(([, pressed, label]) => [label, pressed]))
      .toEqual([["Commits", "false"], ['<span class="max-md:hidden">Site visits</span><span class="md:hidden">Visits</span>', "true"]])
    expect(html.indexOf("Numbers on the chart")).toBeLessThan(html.indexOf('id="window"'))
  })

  test("has no pills with one number", () => {
    const html = read([commits], { commits: -1 })

    expect(html).toContain(">283<")
    expect(html).not.toContain("os-pill")
  })
})
