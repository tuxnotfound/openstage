import { BARS, KEY_DASHES } from "./lines"

// A number's line as a short sample, in a toggle, a column's head or the
// tooltip's: solid, dotted or dashed by its place in the line order, or
// three bars for a number drawn in bars (as charts/_key).
export default function LineKey({ line, className = "h-1.5 w-[22px]" }: { line: number; className?: string }) {
  return (
    <svg className={`${className} flex-none overflow-visible`} viewBox="0 0 22 6" aria-hidden="true">
      {line === BARS
        ? <path d="M4 2.5h3.5v4.5h-3.5ZM9.25 -1h3.5v8h-3.5ZM14.5 1h3.5v6h-3.5Z" fill="currentColor" />
        : <line x1="3" y1="3" x2="19" y2="3" stroke="currentColor" strokeWidth="3" strokeLinecap="round" strokeDasharray={KEY_DASHES[line] || undefined} />}
    </svg>
  )
}
