import { Controller } from "@hotwired/stimulus"

// A project's features in the entry box: Draft from counts the features
// picked and waits for one.
export default class extends Controller {
  static targets = ["go"]

  connect() {
    this.count()
  }

  count() {
    const picked = this.element.querySelectorAll("input[type='checkbox']:checked").length
    this.goTarget.disabled = picked === 0
    this.goTarget.textContent = `Draft from ${picked} feature${picked === 1 ? "" : "s"}`
  }
}
