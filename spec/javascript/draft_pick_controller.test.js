import { describe, expect, test, vi } from "vitest"
import DraftPickController from "../../app/javascript/controllers/draft_pick_controller.js"

// Stimulus is served by the importmap, not Node: a bare class stands in, and
// each test sets the element and target Stimulus would.
vi.mock("@hotwired/stimulus", () => ({ Controller: class {} }))

describe("A project's features in the entry box", () => {
  test("Draft from waits for a feature, then counts the ones picked", () => {
    const boxes = [false, false, false].map((checked) => ({ checked }))
    const controller = new DraftPickController()
    Object.assign(controller, {
      element: { querySelectorAll: () => boxes.filter((box) => box.checked) },
      goTarget: { disabled: false, textContent: "" },
    })

    controller.connect()
    expect([controller.goTarget.disabled, controller.goTarget.textContent]).toEqual([true, "Draft from 0 features"])

    boxes[0].checked = true
    controller.count()
    expect([controller.goTarget.disabled, controller.goTarget.textContent]).toEqual([false, "Draft from 1 feature"])

    boxes[2].checked = true
    controller.count()
    expect(controller.goTarget.textContent).toEqual("Draft from 2 features")
  })
})
