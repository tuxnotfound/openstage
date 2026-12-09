import { describe, expect, test, vi } from "vitest"
import DraftPickController from "../../app/javascript/controllers/draft_pick_controller.js"

// Stimulus is served by the importmap, not Node: a bare class stands in, and
// each test sets the targets Stimulus would.
vi.mock("@hotwired/stimulus", () => ({ Controller: class {} }))

function menu(ticks) {
  const boxes = ticks.map((checked) => ({ checked }))
  const controller = new DraftPickController()
  Object.assign(controller, {
    hasFeaturesTarget: true,
    hasGoTarget: true,
    projectsTarget: { hidden: true },
    featuresTarget: { hidden: false, querySelectorAll: () => boxes.filter((box) => box.checked) },
    goTarget: { disabled: false, textContent: "" },
  })
  controller.connect()
  return { controller, boxes }
}

describe("Draft an entry's features", () => {
  test("Draft from waits for a feature, then counts the ones ticked", () => {
    const { controller, boxes } = menu([false, false, false])
    expect([controller.goTarget.disabled, controller.goTarget.textContent]).toEqual([true, "Draft from 0 features"])

    boxes[0].checked = true
    controller.count()
    expect([controller.goTarget.disabled, controller.goTarget.textContent]).toEqual([false, "Draft from 1 feature"])

    boxes[2].checked = true
    controller.count()
    expect(controller.goTarget.textContent).toEqual("Draft from 2 features")
  })

  test("the back arrow shows the projects again without following its link", () => {
    const { controller } = menu([true])
    const event = { preventDefault: vi.fn() }

    controller.back(event)
    expect(event.preventDefault).toHaveBeenCalled()
    expect([controller.featuresTarget.hidden, controller.projectsTarget.hidden]).toEqual([true, false])
  })
})
