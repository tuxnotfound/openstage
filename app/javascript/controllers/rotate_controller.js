import { Controller } from "@hotwired/stimulus"

// Shows its items one at a time, the first as the server drew it and the rest
// in a random order, the next fading in every few seconds. It holds while the
// pointer or focus is on it. With reduced motion, or a single item, it shows
// one and stays. Its dots, if it has them, mark the item shown, and a click on
// one shows that item and stops the turning. media: a screen it turns on
// alone, its items' classes drawing the others (the landing's hero, wide
// screens only); hidden: the classes an item is hidden with.
export default class extends Controller {
  static targets = ["item", "dot"]
  static classes = ["hidden"]
  static values = { interval: { type: Number, default: 4500 }, media: String }

  connect() {
    this.order = [0, ...shuffled(this.itemTargets.length).filter((i) => i !== 0)]
    this.at = 0
    this.held = false
    this.stopped = matchMedia("(prefers-reduced-motion: reduce)").matches || this.itemTargets.length < 2
    if (this.mediaValue && !matchMedia(this.mediaValue).matches) return
    this.itemTargets.forEach((item, i) => { item.inert = i !== 0 })
    this.timer = setInterval(() => this.next(), this.intervalValue)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  next() {
    if (this.stopped || this.held) return
    this.at = (this.at + 1) % this.order.length
    this.show(this.order[this.at])
  }

  pick({ params: { index } }) {
    this.stopped = true
    this.at = this.order.indexOf(index)
    this.show(index)
  }

  show(shown) {
    const hidden = this.hasHiddenClass ? this.hiddenClasses : ["opacity-0"]
    this.itemTargets.forEach((item, i) => {
      hidden.forEach((name) => item.classList.toggle(name, i !== shown))
      item.inert = i !== shown
    })
    this.dotTargets.forEach((dot, i) => dot.setAttribute("aria-current", i === shown))
  }

  hold() {
    this.held = true
  }

  release() {
    this.held = false
  }
}

// 0 to n - 1 in a random order.
function shuffled(n) {
  const order = Array.from({ length: n }, (_, i) => i)
  for (let i = n - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[order[i], order[j]] = [order[j], order[i]]
  }
  return order
}
