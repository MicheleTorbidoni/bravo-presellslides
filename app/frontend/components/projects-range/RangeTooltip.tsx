import * as React from "react"
import { cn } from "@/lib/utils"
import {
  NOT_AVAILABLE,
  formatCompact,
  formatEuro,
  type ProjectsRangeTexts,
  type RangeProject,
} from "@/lib/projects-range"

// Share of the total as a whole percentage ("48%").
function formatPercent(share: number): string {
  return `${Math.round(share * 100)}%`
}

const VIEWPORT_MARGIN = 8 // px kept free between the tooltip and the screen edge
const GAP = 10 // px between the tooltip's tip and the strip
const ARROW = 8 // px, half-width of the tip triangle
const ARROW_INSET = 12 // px, keeps the tip off the rounded corners

type Position = { left: number; top: number; arrowX: number; above: boolean }

// The hover tooltip of the range strip. Rendered only while a bar is active —
// i.e. never during SSR — so measuring the DOM here is safe. It is placed
// above the strip, centred on the bar, then clamped horizontally so it never
// leaves the viewport; the tip stays on the bar even when the box is shifted.
// If there is no room above (page scrolled), it flips below the strip.
export function RangeTooltip({
  project,
  xPct,
  stripRef,
  legend,
  monthLabel,
  showCompany = false,
}: {
  project: RangeProject
  xPct: number
  stripRef: React.RefObject<HTMLDivElement | null>
  legend: ProjectsRangeTexts["legend"]
  monthLabel: string // "feb 2024" (possibly remapped by the "last X months" setting)
  showCompany?: boolean
}) {
  const tipRef = React.useRef<HTMLDivElement>(null)
  const [pos, setPos] = React.useState<Position | null>(null)

  React.useLayoutEffect(() => {
    const strip = stripRef.current
    const tip = tipRef.current
    if (!strip || !tip) return

    const stripRect = strip.getBoundingClientRect()
    const tipW = tip.offsetWidth
    const tipH = tip.offsetHeight
    const viewportW = document.documentElement.clientWidth
    const barX = (stripRect.width * xPct) / 100

    const desired = stripRect.left + barX - tipW / 2
    const maxLeft = Math.max(VIEWPORT_MARGIN, viewportW - VIEWPORT_MARGIN - tipW)
    const clamped = Math.min(Math.max(desired, VIEWPORT_MARGIN), maxLeft)
    const left = clamped - stripRect.left

    const arrowX = Math.min(
      Math.max(barX - left, ARROW_INSET),
      Math.max(ARROW_INSET, tipW - ARROW_INSET),
    )
    const above = stripRect.top - tipH - GAP >= VIEWPORT_MARGIN
    const top = above ? -tipH - GAP : stripRect.height + GAP

    setPos({ left, top, arrowX, above })
  }, [project, xPct, stripRef, showCompany, monthLabel])

  const rows: [string, string][] = [
    ["Dipendenti", project.employees == null ? NOT_AVAILABLE : String(project.employees)],
    ["Fatturato", project.revenue == null ? NOT_AVAILABLE : formatCompact(project.revenue)],
  ]

  return (
    <div
      ref={tipRef}
      role="tooltip"
      data-testid="range-tooltip"
      className={cn(
        "pointer-events-none absolute z-20 w-max min-w-56 rounded-md bg-accent-display px-4 py-2.5 text-page shadow-lg",
        pos ? "visible" : "invisible",
      )}
      style={{ left: pos?.left ?? 0, top: pos?.top ?? 0 }}
    >
      <span
        aria-hidden
        className={cn(
          "absolute h-0 w-0 border-x-transparent",
          pos?.above === false
            ? "-top-2 border-b-8 border-b-accent-display"
            : "-bottom-2 border-t-8 border-t-accent-display",
        )}
        style={{
          left: (pos?.arrowX ?? 0) - ARROW,
          borderLeftWidth: ARROW,
          borderRightWidth: ARROW,
        }}
      />
      <div className="text-right">
        <div className="font-display text-xl font-semibold leading-tight tabular-nums">
          {formatEuro(project.total)}
        </div>
        <div className="flex items-baseline justify-between gap-3 text-xs leading-tight">
          <span className="max-w-52 truncate text-left font-semibold" data-testid="tooltip-company">
            {showCompany ? project.company : null}
          </span>
          <span className="shrink-0 opacity-80" data-testid="tooltip-month">{monthLabel}</span>
        </div>
      </div>
      <dl className="mt-1.5 grid grid-cols-[1fr_auto_auto] gap-x-3 text-sm leading-snug">
        <dt className="flex items-center gap-2">
          <span aria-hidden className="h-2.5 w-2.5 rounded-full bg-chart-analysis ring-2 ring-page/70" />
          {legend.analysis}
        </dt>
        <dd className="m-0 pl-3 text-right tabular-nums">{formatEuro(project.analysis_net)}</dd>
        <dd className="m-0 w-9 text-right tabular-nums opacity-80">{formatPercent(project.analysis_net / project.total)}</dd>
        <dt className="flex items-center gap-2">
          <span aria-hidden className="h-2.5 w-2.5 rounded-full bg-chart-subscription ring-2 ring-page/70" />
          {legend.subscription}
        </dt>
        <dd className="m-0 pl-3 text-right tabular-nums">{formatEuro(project.subscription)}</dd>
        <dd className="m-0 w-9 text-right tabular-nums opacity-80">{formatPercent(project.subscription_share)}</dd>
        <dt className="flex items-center gap-2">
          <span aria-hidden className="h-2.5 w-2.5 rounded-full bg-chart-resources ring-2 ring-page/70" />
          {legend.resources}
        </dt>
        <dd className="m-0 pl-3 text-right tabular-nums">{formatEuro(project.resources)}</dd>
        <dd className="m-0 w-9 text-right tabular-nums opacity-80">{formatPercent(project.resources_share)}</dd>
      </dl>
      <dl className="mt-1.5 grid grid-cols-[1fr_auto] gap-x-6 border-t border-page/30 pt-1.5 text-sm leading-snug">
        {rows.map(([label, value]) => (
          <React.Fragment key={label}>
            <dt>{label}</dt>
            <dd className="m-0 text-right tabular-nums">{value}</dd>
          </React.Fragment>
        ))}
      </dl>
    </div>
  )
}
