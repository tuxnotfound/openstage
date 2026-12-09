import { afterEach, beforeEach, describe, expect, test, vi } from "vitest"
import ReloadController from "../../app/javascript/controllers/reload_controller.js"

// The controller extends Stimulus's, which the importmap serves in the browser
// and Node does not have: a bare class stands in, and each test sets the value
// Stimulus would.
vi.mock("@hotwired/stimulus", () => ({ Controller: class {} }))

const page = "https://openstage.dev/dashboard/recap"

describe("The first sync's card", () => {
  let refresh, reload, controller

  function card({ typing = false } = {}) {
    vi.stubGlobal("window", { Turbo: { session: { refresh } } })
    vi.stubGlobal("location", { href: page, reload })
    vi.stubGlobal("document", {
      baseURI: page,
      activeElement: typing ? { matches: () => true } : null,
      querySelectorAll: () => [],
    })
    controller = new ReloadController()
    controller.everyValue = 10000
    controller.connect()
  }

  beforeEach(() => {
    vi.useFakeTimers()
    refresh = vi.fn()
    reload = vi.fn()
  })

  afterEach(() => {
    controller.disconnect()
    vi.useRealTimers()
    vi.unstubAllGlobals()
  })

  test("refreshes the page through Turbo every turn and never reloads it, which would count a visit", () => {
    card()
    vi.advanceTimersByTime(20000)

    expect(refresh.mock.calls).toEqual([[page, { scroll: "preserve" }], [page, { scroll: "preserve" }]])
    expect(reload).not.toHaveBeenCalled()
  })

  test("skips a turn while a field has focus", () => {
    card({ typing: true })
    vi.advanceTimersByTime(20000)

    expect(refresh).not.toHaveBeenCalled()
  })

  test("stops once the card leaves the page", () => {
    card()
    controller.disconnect()
    vi.advanceTimersByTime(20000)

    expect(refresh).not.toHaveBeenCalled()
  })
})
