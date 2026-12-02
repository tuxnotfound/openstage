import { Controller } from "@hotwired/stimulus"

// Reloads the page every few seconds while a wait lasts (the first sync's
// card), and skips a turn while a field has focus or holds typing a reload
// would lose, such as the dashboard's entry box.
export default class extends Controller {
  static values = { every: { type: Number, default: 10000 } }

  connect() {
    this.timer = setInterval(() => { if (!typing()) location.reload() }, this.everyValue)
  }

  disconnect() {
    clearInterval(this.timer)
  }
}

function typing() {
  if (document.activeElement?.matches("input, textarea, select, [contenteditable]")) return true

  return [...document.querySelectorAll("input, textarea")].some((field) => field.value !== field.defaultValue)
}
