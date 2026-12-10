import { Controller } from "@hotwired/stimulus"

// Post to X's ask for the builder's X username (dashboard/_post_to_x): its
// field is part of the form only while the menu is open, so Post entry
// never waits on it, and takes the focus as the menu opens. Once Post to X
// goes, the menu shuts, after the form has read the field.
export default class extends Controller {
  static targets = ["field"]

  toggle() {
    this.fieldTarget.disabled = !this.element.open
    if (this.element.open) this.fieldTarget.focus()
  }

  sent() {
    if (this.fieldTarget.checkValidity()) setTimeout(() => { this.element.open = false })
  }
}
