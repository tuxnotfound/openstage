import { Controller } from "@hotwired/stimulus"

// Brings the page in again every few seconds while a wait lasts (the first
// sync's card), and skips a turn while a field has focus or holds typing a
// refresh would lose, such as the dashboard's entry box. Through Turbo, not
// location.reload(): a reload runs the site's own visit counter (/v.js) again,
// so a builder waiting out their first sync counted as a visit every turn.
// Turbo's refresh keeps the scroll where it was, as a reload did, and skips a
// turn while the last one is still on its way.
export default class extends Controller {
  static values = { every: { type: Number, default: 10000 } }

  connect() {
    this.timer = setInterval(() => { if (!typing()) refresh() }, this.everyValue)
  }

  disconnect() {
    clearInterval(this.timer)
  }
}

function refresh() {
  window.Turbo.session.refresh(document.baseURI, { scroll: "preserve" })
}

function typing() {
  if (document.activeElement?.matches("input, textarea, select, [contenteditable]")) return true

  return [...document.querySelectorAll("input, textarea")].some((field) => field.value !== field.defaultValue)
}
