import { Controller } from "@hotwired/stimulus"

// Draft an entry's second step, a project's features: the back arrow shows
// the projects again without a page load, and Draft from counts the
// features ticked and waits for one.
export default class extends Controller {
  static targets = ["projects", "features", "go"]

  connect() {
    this.count()
  }

  back(event) {
    if (!this.hasFeaturesTarget) return
    event.preventDefault()
    this.featuresTarget.hidden = true
    this.projectsTarget.hidden = false
  }

  count() {
    if (!this.hasGoTarget) return
    const ticked = this.featuresTarget.querySelectorAll("input[type='checkbox']:checked").length
    this.goTarget.disabled = ticked === 0
    this.goTarget.textContent = `Draft from ${ticked} feature${ticked === 1 ? "" : "s"}`
  }
}
