import { useEffect, useLayoutEffect, useRef, useState, type Ref } from "react"
import { createPortal } from "react-dom"
import { csrfToken } from "../filter/ProjectsTable"

// The dashboard's tour for a builder who has just signed up (Tours), on the
// page it is on: a card under the part of the page it names, which is
// ringed. On the dashboard its first three stops move on with Next. Its
// fourth and fifth move on with what they ring, clicked by the builder or
// by Next: a project whose site visits wait to be set up, whose numbers
// open, and their Set up site visits, which opens that page; it goes back
// to the fourth once that is gone, the numbers closed or another project's
// open. On that page its sixth points at the steps, with Done. Skip ends it
// at any of the first five. It reports each stop as it shows, the click and
// its skips, the click's report outliving the page. A
// card whose part is not on the page points at its fallback; a part in a
// hidden tab brings its tab back first; a card whose part is unseen, as the
// list is on a phone while a project's numbers lie over it, waits unseen
// too. Every word but "of" is the server's.

// next: Next moves on. open: moves on once `until` is open, which Next
// does by clicking the part. click: a click on the part, or Next's, reports
// setup; back a card once `until` closes. done: Done alone, which puts it
// away.
export type TourStop = {
  anchor: string
  fallback: string
  stop: number
  // The steps it reports as it shows, and as Skip is pressed there
  // (Tours::STEPS).
  step: string
  skip?: string
  action: "next" | "open" | "click" | "done"
  until?: string
  title: string
  text: string
}

export type TourProps = {
  // Where it reports its steps (DashboardToursController).
  path: string
  stops: TourStop[]
  // How many stops the whole tour has, on every page.
  count: number
  words: { next: string; skip: string; done: string }
}

type Box = { top: number; left: number; width: number; height: number }
type Size = { width: number; height: number }
export type Spot = { top: number; left: number }

const GUTTER = 16
const GAP = 12
const RING = "os-tour-on"

// Where the card goes for its part of the page, both in the page's own
// coordinates: under the part, or above it when the page ends too soon
// below; its left edge on the part's, inside the page's gutters.
export function place(part: Box, card: Size, page: Size): Spot {
  const left = Math.max(GUTTER, Math.min(part.left, page.width - GUTTER - card.width))
  const below = part.top + part.height + GAP
  const above = below + card.height > page.height - GUTTER && part.top - GAP - card.height >= GUTTER
  return { top: above ? part.top - GAP - card.height : below, left }
}

// The step a Skip reports: its card's own, else skip_ and its stop.
export function skipStep(stop: TourStop): string {
  return stop.skip ?? `skip_${stop.stop}`
}

// On the page and within reach: drawn, and not in a part the page holds out
// of reach (inert), as a project's numbers are while closed.
export function usable(element: Element | null): boolean {
  return !!element && element.getClientRects().length > 0 && !element.closest("[inert]")
}

// Seen: not faded out or hidden, itself or anything it sits in.
function seen(element: HTMLElement): boolean {
  return element.checkVisibility?.({ opacityProperty: true, visibilityProperty: true }) ?? true
}

// Where the page ends without the card, which would otherwise make room for
// itself below whatever it points at.
function pageEnd(card: Element | null): number {
  const bottoms = [...document.body.children].filter((each) => each !== card).map((each) => each.getBoundingClientRect().bottom)
  return Math.max(0, ...bottoms) + window.scrollY
}

function find(anchor: string): HTMLElement | null {
  return document.querySelector<HTMLElement>(`[data-tour="${anchor}"]`)
}

function partOf(stop: TourStop): HTMLElement | null {
  const part = find(stop.anchor) ?? find(stop.fallback)
  const panel = part?.closest<HTMLElement>("[role=tabpanel]")
  if (part && panel && !usable(panel)) document.querySelector<HTMLElement>(`[aria-controls="${panel.id}"]`)?.click()
  return part
}

function report(path: string, step: string) {
  void fetch(path, {
    method: "PATCH", credentials: "same-origin", keepalive: true,
    headers: { "Content-Type": "application/json", Accept: "application/json", "X-CSRF-Token": csrfToken() },
    body: JSON.stringify({ step }),
  }).catch(() => null)
  window.Turbo?.cache.exemptPageFromCache()
}

export default function TourIsland({ path, stops, count, words }: TourProps) {
  const [index, setIndex] = useState(0)
  const [gone, setGone] = useState(false)
  const [spot, setSpot] = useState<Spot | null>(null)
  const [unseen, setUnseen] = useState(false)
  // Bumped when the page swaps the card's part for another, as the numbers
  // do when the builder opens a different project.
  const [seek, setSeek] = useState(0)
  const ringed = useRef<HTMLElement | null>(null)
  const card = useRef<HTMLElement>(null)
  const title = useRef<HTMLHeadingElement>(null)
  const told = useRef(new Set<string>())
  const stop = stops[index]

  const tell = (step: string) => {
    if (told.current.has(step)) return
    told.current.add(step)
    report(path, step)
  }

  // The card's part, ringed and in view, and the card placed by it; placed
  // again as the part, the card or the page change size, as the numbers
  // slide in or out, and on scroll, since the numbers stay in view as it
  // goes.
  useLayoutEffect(() => {
    if (gone || !stop) return
    const part = partOf(stop)
    if (!part) return setGone(true)
    ringed.current = part
    part.classList.add(RING)
    part.scrollIntoView({ block: stop.action === "next" && index > 0 ? "center" : "nearest" })

    const measure = () => {
      const box = part.getBoundingClientRect()
      const size = card.current?.getBoundingClientRect() ?? { width: 0, height: 0 }
      const page = { width: document.documentElement.clientWidth, height: pageEnd(card.current) }
      const next = place({ top: box.top + window.scrollY, left: box.left + window.scrollX, width: box.width, height: box.height }, size, page)
      setSpot((was) => (was?.top === next.top && was.left === next.left ? was : next))
      setUnseen(!seen(part))
    }
    measure()
    const watch = new ResizeObserver(measure)
    watch.observe(part)
    watch.observe(document.body)
    if (card.current) watch.observe(card.current)
    // The numbers opening or closing, with or without their slide.
    let frame = 0
    const slide = new MutationObserver(() => {
      cancelAnimationFrame(frame)
      frame = requestAnimationFrame(measure)
    })
    slide.observe(document.body, { subtree: true, attributes: true, attributeFilter: ["inert", "class"] })
    window.addEventListener("scroll", measure, { passive: true })
    document.addEventListener("transitionend", measure)
    // Caught on its way down, before the link leaves the page.
    const chosen = (event: MouseEvent) => {
      if (!(event.target instanceof Element) || !event.target.closest(`[data-tour="${stop.anchor}"]`)) return
      report(path, "setup")
      setGone(true)
    }
    if (stop.action === "click") document.addEventListener("click", chosen, true)
    return () => {
      watch.disconnect()
      slide.disconnect()
      cancelAnimationFrame(frame)
      window.removeEventListener("scroll", measure)
      document.removeEventListener("transitionend", measure)
      document.removeEventListener("click", chosen, true)
      part.classList.remove(RING)
      ringed.current = null
    }
  }, [gone, stop, index, path, seek])

  // The card follows the page: to its part's new copy when the page swaps
  // it, and, at the third stop, on once a Set up site visits opens and back
  // once it goes.
  useEffect(() => {
    if (gone || !stop) return
    const check = () => {
      const open = !!stop.until && usable(find(stop.until))
      if (stop.action === "open" && open) {
        setIndex(index + 1)
      } else if (stop.action === "click" && !open) {
        setIndex(index - 1)
      } else {
        const part = find(stop.anchor) ?? find(stop.fallback)
        if (part && ringed.current && part !== ringed.current) setSeek(seek + 1)
      }
    }
    check()
    const watch = new MutationObserver(check)
    watch.observe(document.body, { subtree: true, childList: true, attributes: true, attributeFilter: ["inert", "class"] })
    return () => watch.disconnect()
  })

  // Kept in view wherever it goes, as its part grows or moves.
  useEffect(() => {
    if (!gone && spot && !unseen) card.current?.scrollIntoView({ block: "nearest" })
  }, [gone, spot, unseen])

  // A card with a button of its own is read out as it comes; a card that
  // asks for a click puts the focus on what to click.
  useEffect(() => {
    if (gone || !spot || !stop) return
    if (stop.action === "next" || stop.action === "done") title.current?.focus({ preventScroll: true })
    else find(stop.anchor)?.focus({ preventScroll: true })
  }, [gone, index, spot === null])

  useEffect(() => {
    if (!gone && spot && stop) tell(stop.step)
  }, [gone, spot === null, index])

  if (gone || !stop) return null

  return createPortal(
    <section ref={card} className="os-tour" role="dialog" aria-labelledby="tour-title" aria-live="polite"
             style={spot ? { top: spot.top, left: spot.left, visibility: unseen ? "hidden" : undefined } : { visibility: "hidden" }}>
      <Card stop={stop} count={count} title={title} />
      <div className="os-tour-do">
        {stop.action !== "done" && (
          <button type="button" className="os-btn sm" onClick={() => { if (stop.action === "next") setIndex(index + 1); else ringed.current?.click() }}>
            {words.next}
          </button>
        )}
        {stop.action === "done"
          ? <button type="button" className="os-btn sm" onClick={() => setGone(true)}>{words.done}</button>
          : <button type="button" className="os-tour-skip" onClick={() => { report(path, skipStep(stop)); setGone(true) }}>{words.skip}</button>}
      </div>
    </section>,
    document.body,
  )
}

// A card's words: its stop in the tour, its title and its line.
export function Card({ stop, count, title }: { stop: TourStop; count: number; title?: Ref<HTMLHeadingElement> }) {
  return (
    <>
      <p className="os-tour-count">{stop.stop} of {count}</p>
      <h2 id="tour-title" className="os-tour-title" tabIndex={-1} ref={title}>{stop.title}</h2>
      <p className="os-tour-text">{stop.text}</p>
    </>
  )
}
