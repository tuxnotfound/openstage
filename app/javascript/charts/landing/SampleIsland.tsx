import { useEffect, useId, useLayoutEffect, useMemo, useRef, useState } from "react"
import { ends, layout, sampleProjects, type StateId } from "./sample"

// The landing's sample stage (home/_hero): a made-up builder's four projects
// from day 1 to today under the pitch, and what it counts now beside it,
// the number big and five pills to pick another. Every few seconds it turns
// to the next, and the headline's verb (verbs: its box's id) turns with it,
// until a pill is picked. Site visits draw a curve a project, MRR a step,
// commits a bar a week at the foot; launches fly a pennant on their week;
// posts show a draft of the week's commits. The whole life draws once,
// left to right, before anything turns. A visitor who asks for less motion
// gets it still.

export type SampleState = { id: StateId; verb: string; pill: string; short: string; big: string; what: string }
// ai: the draft's note, as a real one words it, its commits in bold.
export type SampleDraft = { project: string; when: string; commits: string; post: string; ai: string; buttons: string[] }
export type SampleProps = { states: SampleState[]; draft: SampleDraft; verbs: string }

// The first turn waits for the drawing, then one every few seconds.
const FIRST_TURN = 5000
const TURN = 3600
const INTRO = 2800
const STACKED = "(max-width: 1179px)"
const PHONE = "(max-width: 599px)"
const STILL = "(prefers-reduced-motion: reduce)"

const matches = (query: string) => typeof window !== "undefined" && window.matchMedia(query).matches

export default function SampleIsland({ states, draft, verbs }: SampleProps) {
  const projects = useMemo(sampleProjects, [])
  const life = useRef<HTMLDivElement>(null)
  const ground = useId()
  const [box, setBox] = useState<{ width: number; height: number } | null>(null)
  const [stacked, setStacked] = useState(() => matches(STACKED))
  const [phone, setPhone] = useState(() => matches(PHONE))
  const [still] = useState(() => matches(STILL))
  const [intro, setIntro] = useState(!still)
  const [at, setAt] = useState(0)
  const [picked, setPicked] = useState(false)
  const state = states[at] ?? states[0]

  useLayoutEffect(() => {
    const element = life.current
    if (!element) return undefined
    const measure = () => setBox({ width: element.clientWidth, height: element.clientHeight })
    measure()
    const observer = new ResizeObserver(measure)
    observer.observe(element)
    return () => observer.disconnect()
  }, [])

  useEffect(() => {
    const offs = ([[STACKED, setStacked], [PHONE, setPhone]] as const).map(([query, set]) => {
      const list = window.matchMedia(query)
      const change = () => set(list.matches)
      list.addEventListener("change", change)
      return () => list.removeEventListener("change", change)
    })
    return () => offs.forEach((off) => off())
  }, [])

  // The intro's rules leave once it has played: a name whose class changed
  // under them would start its fade again.
  useEffect(() => {
    if (!intro) return undefined
    const timer = window.setTimeout(() => setIntro(false), INTRO)
    return () => window.clearTimeout(timer)
  }, [intro])

  useEffect(() => {
    if (still || picked) return undefined
    let every: number | undefined
    const first = window.setTimeout(() => {
      setAt((was) => (was + 1) % states.length)
      every = window.setInterval(() => setAt((was) => (was + 1) % states.length), TURN)
    }, FIRST_TURN)
    return () => {
      window.clearTimeout(first)
      window.clearInterval(every)
    }
  }, [still, picked, states.length])

  // The headline's verb: the one now in, the last one leaving upward. Put
  // back to the first as the island leaves, so a cached page reads as the
  // server drew it.
  const last = useRef(at)
  useEffect(() => {
    const words = [...(document.getElementById(verbs)?.children ?? [])]
    words.forEach((word, n) => {
      word.classList.toggle("on", n === at)
      word.classList.toggle("out", n === last.current && n !== at)
    })
    last.current = at
  }, [at, verbs])
  useEffect(() => () => {
    const words = [...(document.getElementById(verbs)?.children ?? [])]
    words.forEach((word, n) => { word.classList.toggle("on", n === 0); word.classList.remove("out") })
  }, [verbs])

  if (!state) return null
  const [before, after] = draft.ai.split(draft.commits)
  const geometry = box && box.width > 0 ? layout(projects, { ...box, stacked }) : null
  const names = geometry ? ends(projects, geometry, state.id) : null

  return (
    <div className={`os-hero-turn${intro ? " intro" : ""}${still ? " still" : ""}`} data-state={state.id}>
      <div className="os-hero-read">
        <span className="os-tag">Sample stage</span>
        <div key={`big-${at}`} className="os-hero-big os-num">{state.big}</div>
        <div key={`what-${at}`} className="os-hero-what">{state.what}</div>
        <div className="os-hero-pills" role="group" aria-label="What the sample counts">
          {states.map((each, n) => (
            <button key={each.id} type="button" className="os-hero-pill" aria-pressed={n === at}
                    onClick={() => { setPicked(true); setAt(n) }}>
              {phone ? each.short : each.pill}
            </button>
          ))}
        </div>
      </div>

      <div ref={life} className="os-hero-life" aria-hidden="true">
        {geometry && (
          <svg viewBox={`0 0 ${geometry.width} ${geometry.height}`}>
            <defs>
              {projects.map((project) => (
                <linearGradient key={project.colorClass} id={`${ground}${project.colorClass}`} className={`os-ground ${project.colorClass}`} x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0" stopOpacity="0.3" /><stop offset="1" stopOpacity="0" />
                </linearGradient>
              ))}
            </defs>
            <g className="os-hero-bars">
              {geometry.bars.map((bar, i) => (
                <rect key={i} className={`${bar.colorClass} fill-(--project)`} x={bar.x} y={bar.y} width={bar.width} height={bar.height} rx="1.5" />
              ))}
            </g>
            <rect className="os-hero-ring" x={geometry.ring.x} y={geometry.ring.y} width={geometry.ring.width} height={geometry.ring.height} rx="6" />
            {([["os-hero-visits", geometry.visits], ["os-hero-mrr", geometry.mrr]] as const).map(([group, shapes]) => (
              <g key={group} className={group}>
                {shapes.map((shape) => (
                  <g key={shape.colorClass} className={shape.colorClass}>
                    <path d={shape.ground} fill={`url(#${ground}${shape.colorClass})`} />
                    <path className="os-hero-curve" d={shape.d} />
                    <circle className="os-hero-pulse" cx={shape.end[0]} cy={shape.end[1]} r="5" />
                    <circle className="fill-(--project)" cx={shape.end[0]} cy={shape.end[1]} r="5" />
                  </g>
                ))}
              </g>
            ))}
            <line className="os-hero-foot" x1="0" x2={geometry.width} y1={geometry.barsFoot + 1} y2={geometry.barsFoot + 1} />
          </svg>
        )}
        {geometry?.days.map((day) => (
          <span key={day.text} className={`os-hero-day ${day.kind}`} style={{ left: day.left, top: geometry.barsFoot + 10 }}>{day.text}</span>
        ))}
        {geometry?.flags.map((flag) => (
          <div key={flag.text} className={`os-hero-flag ${flag.colorClass}${flag.onLeft ? " left" : ""}`}
               style={{ left: flag.left, top: flag.top, height: flag.height }}>
            <i /><b>{flag.text}</b>
          </div>
        ))}
        <article className="os-hero-draft" style={geometry?.card ?? undefined}>
          <div className="os-hero-from"><i className="os-project-1" /><b>{draft.project}</b><span>{draft.when}</span></div>
          <p className="os-hero-post">{draft.post}</p>
          <p className="os-hero-ai">{before}<b>{draft.commits}</b>{after}</p>
          <div className="os-hero-do">
            {draft.buttons.map((word, i) => <span key={word} className={i === draft.buttons.length - 1 ? "os-btn sm" : "os-btn2 sm"}>{word}</span>)}
          </div>
        </article>
      </div>

      <div className="os-hero-ends" aria-hidden="true">
        {names && geometry && projects.map((project, n) => {
          const name = names[n]
          if (!name) return null
          return (
            <div key={project.name} className={`os-hero-end ${project.colorClass}${name.off ? " off" : ""}${name.gone ? " gone" : ""}`}
                 style={stacked ? undefined : { left: geometry.ends, top: name.y - 11 }}>
              <i /><b>{project.name}</b><span>{name.text}</span>
            </div>
          )
        })}
      </div>
    </div>
  )
}
