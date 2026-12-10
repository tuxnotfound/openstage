import type { ReactNode } from "react"
import type { NumberView } from "../types"
import type { Target } from "../useView"
import { readKey, type Lines } from "./lines"

// A builder's or a project's page's numbers at the top right of its first panel, as the
// landing's sample reads its own out (charts/_readout): the number drawn in
// lines big, else the one in bars, with what it counts; a pill per number
// the page has while it has two or more, each asking for its view on click
// and warming it when the pointer or focus reaches it, by its short name on
// a phone; then the window.

type Props = {
  numbers: NumberView[]
  lines: Lines
  pick: (key: string) => Target
  pills: ReactNode
  className?: string
}

export default function Readout({ numbers, lines, pick, pills, className = "" }: Props) {
  const key = readKey(lines)
  const number = numbers.find((each) => each.key === key) ?? numbers[0]

  return (
    <div className={`os-stage-read ${className}`}>
      {number && (
        <>
          <div className="os-hero-big os-num">{number.value}</div>
          <div className="os-hero-what">{number.what}</div>
        </>
      )}
      {numbers.length > 1 && (
        <div className="os-pills os-stage-numbers" role="group" aria-label="Numbers on the chart">
          {numbers.map((each) => {
            const to = pick(each.key)
            return (
              <button key={each.key} type="button" className="os-pill" aria-pressed={each === number}
                      onClick={to.go} onPointerEnter={to.warm} onFocus={to.warm}><Name number={each} /></button>
            )
          })}
        </div>
      )}
      {pills}
    </div>
  )
}

// A pill's name: its short one on a phone, where the label has no room.
function Name({ number }: { number: NumberView }) {
  if (number.short === number.label) return number.label
  return (
    <>
      <span className="max-md:hidden">{number.label}</span>
      <span className="md:hidden">{number.short}</span>
    </>
  )
}
