import { renderToStaticMarkup } from "react-dom/server"
import { describe, expect, test } from "vitest"
import { Card, place, skipStep, type TourStop } from "../../app/javascript/charts/dashboard/TourIsland"

const card = { width: 340, height: 170 }

describe("where the card goes", () => {
  test("under its part, its left edge on the part's", () => {
    expect(place({ top: 200, left: 120, width: 600, height: 80 }, card, { width: 1440, height: 2400 })).toEqual({ top: 292, left: 120 })
  })

  test("inside the page's gutters on a phone, where the card is the page's width less them", () => {
    const phone = { width: 390, height: 2400 }
    expect(place({ top: 200, left: 16, width: 358, height: 52 }, { width: 358, height: 190 }, phone).left).toBe(16)
    expect(place({ top: 200, left: 300, width: 44, height: 24 }, { width: 358, height: 190 }, phone).left).toBe(16)
    expect(place({ top: 200, left: 1300, width: 44, height: 24 }, card, { width: 1440, height: 2400 }).left).toBe(1084)
  })

  test("above its part when the page ends too soon below it, and under it when there is no room above either", () => {
    expect(place({ top: 900, left: 40, width: 600, height: 52 }, card, { width: 1440, height: 1000 })).toEqual({ top: 718, left: 40 })
    expect(place({ top: 60, left: 40, width: 600, height: 52 }, card, { width: 1440, height: 200 })).toEqual({ top: 124, left: 40 })
  })
})

describe("a card", () => {
  const stop = (fields: Partial<TourStop>): TourStop =>
    ({ anchor: "entry", fallback: "entry", stop: 1, step: "shown", action: "next", title: "Post what you build", text: "Write a line when you ship.", ...fields })

  test("says which stop it is in, its title and its line", () => {
    const html = renderToStaticMarkup(<Card stop={stop({})} count={5} />)

    expect(html).toContain("1 of 5")
    expect(html).toContain('<h2 id="tour-title" class="os-tour-title" tabindex="-1">Post what you build</h2>')
    expect(html).toContain("Write a line when you ship.")
  })

  test("the last, on Set up site visits, says 6 of 6", () => {
    expect(renderToStaticMarkup(<Card stop={stop({ anchor: "steps", stop: 6, action: "done" })} count={6} />)).toContain("6 of 6")
  })

  test("reports a Skip at the stop it was pressed, by the step the server names for it", () => {
    expect(skipStep(stop({ stop: 3, skip: "skip_pin" }))).toBe("skip_pin")
    expect(skipStep(stop({ stop: 4, skip: "skip_3" }))).toBe("skip_3")
    expect(skipStep(stop({ stop: 2 }))).toBe("skip_2")
  })
})
