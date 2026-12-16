import * as React from "react"
import { cn } from "@/lib/utils"
import {
  nearestProject,
  xPercent,
  type Range,
  type RangeProject,
} from "@/lib/projects-range"

// A histogram under the range strip: one column per project, at the very same
// x as its bar above, as tall as one of its company values (revenue or
// employees) on a logarithmic scale — revenue spans € 0.7M to € 200M+, so a
// linear scale would flatten almost every column. The scale is fixed on the
// real values (±25%, the plausible jitter), so toggling the plausible invoices
// never rescales it. Projects without the value get no column.
//
// Hover is shared with the strip: the active project's column is highlighted
// and the others dimmed; hovering here also selects the nearest project.
//
// mode "curve" draws the same values as a line through one dot per project
// (left to right, in total order) instead of columns — kept side by side with
// "bars" to decide which reads better, then one will be removed. showTrend
// overlays the "linear growth" perception line: a straight dashed line from
// the lowest value at the left end to the highest at the right end (straight on
// screen, i.e. a visual cue, not linear in euro on the log scale).
export function RangeHistogram({
  title,
  hint,
  testId,
  projects,
  realProjects,
  range,
  value,
  format,
  activeId,
  onActiveChange,
  mode = "bars",
  showTrend = false,
}: {
  title: string
  hint: string
  testId: string
  projects: RangeProject[]
  realProjects: RangeProject[]
  range: Range
  value: (p: RangeProject) => number | null
  format: (v: number) => string
  activeId: string | null
  onActiveChange: (id: string | null) => void
  mode?: "bars" | "curve"
  showTrend?: boolean
}) {
  const scale = React.useMemo(() => {
    const known = realProjects.map(value).filter((v): v is number => v != null && v > 0)
    if (known.length === 0) return null
    const lo = Math.log(Math.min(...known) * 0.75)
    const hi = Math.log(Math.max(...known) * 1.25)
    return { lo, hi, min: Math.min(...known), max: Math.max(...known) }
  }, [realProjects, value])

  const withValue = projects.filter((p) => (value(p) ?? 0) > 0)
  const active = projects.find((p) => p.id === activeId) ?? null

  function heightPct(v: number): number {
    if (!scale || scale.hi <= scale.lo) return 100
    const t = (Math.log(v) - scale.lo) / (scale.hi - scale.lo)
    return 8 + Math.min(1, Math.max(0, t)) * 92 // never fully flat
  }

  // Y axis: five ticks evenly spaced on the (log) scale — bottom, quartiles,
  // top — each labelled with its value and drawn as a faint gridline.
  const ticks = scale
    ? [0, 0.25, 0.5, 0.75, 1].map((t) => {
        const v = Math.exp(scale.lo + t * (scale.hi - scale.lo))
        return { v, pct: heightPct(v) }
      })
    : []
  const activeValue = active ? value(active) : null

  function handleMouseMove(event: React.MouseEvent<HTMLDivElement>) {
    const rect = event.currentTarget.getBoundingClientRect()
    const hit = nearestProject(event.clientX - rect.left, rect.width, withValue, range)
    onActiveChange(hit?.id ?? null)
  }

  return (
    <section className="mt-6" data-testid={testId} aria-label={title}>
      <div className="mb-1 flex items-baseline justify-between gap-4 text-sm">
        <span className="font-medium text-ink-display">
          {title} <span className="font-normal text-ink-muted">({hint})</span>
        </span>
        {scale && <span className="text-ink-muted tabular-nums">max {format(scale.max)}</span>}
      </div>
      <div
        className="relative h-32 w-full border-b-2 border-hairline bg-surface sm:h-44"
        onMouseMove={handleMouseMove}
        onMouseLeave={() => onActiveChange(null)}
      >
        {/* Y axis — labels sit in the strip's empty left padding, so the x
            alignment with the bars above is untouched. */}
        {ticks.map(({ v, pct }) => (
          <div
            key={pct}
            aria-hidden
            className="pointer-events-none absolute inset-x-0 border-t border-dashed border-hairline"
            style={{ bottom: `${pct.toFixed(2)}%` }}
          >
            <span
              data-axis-tick
              className="absolute left-1 -translate-y-1/2 text-[10px] leading-none text-ink-muted tabular-nums"
            >
              {format(v)}
            </span>
          </div>
        ))}

        {/* Value of the hovered project, next to its column / node. */}
        {active && activeValue != null && activeValue > 0 && (
          <span
            data-testid={`${testId}-value`}
            className={cn(
              "pointer-events-none absolute z-20 mb-2 whitespace-nowrap rounded bg-accent-display px-1.5 py-0.5 text-xs font-medium text-page tabular-nums",
              xPercent(active.total, range) > 85 ? "-translate-x-full" : xPercent(active.total, range) < 15 ? "" : "-translate-x-1/2",
            )}
            style={{
              left: `${xPercent(active.total, range)}%`,
              bottom: `${Math.min(heightPct(activeValue), 86).toFixed(2)}%`,
            }}
          >
            {format(activeValue)}
          </span>
        )}

        {mode === "bars" &&
          withValue.map((p) => {
            const isActive = p.id === activeId
            return (
              <div
                key={p.id}
                data-histogram-id={p.id}
                data-active={isActive || undefined}
                className={cn(
                  "absolute bottom-0 w-1.5 -translate-x-1/2 transition-opacity duration-150 sm:w-2",
                  isActive ? "z-10 bg-accent-display" : "bg-ink-muted/45",
                  active && !isActive && "opacity-40",
                )}
                style={{
                  left: `${xPercent(p.total, range)}%`,
                  height: `${heightPct(value(p) as number).toFixed(2)}%`,
                }}
              />
            )
          })}

        {(mode === "curve" || (showTrend && scale)) && (
          <svg
            aria-hidden
            className="pointer-events-none absolute inset-0 h-full w-full overflow-visible"
            viewBox="0 0 100 100"
            preserveAspectRatio="none"
          >
            {mode === "curve" && (
              <polyline
                data-testid={`${testId}-curve`}
                className={cn("fill-none stroke-ink-muted transition-opacity", active && "opacity-50")}
                strokeWidth={1.5}
                strokeLinejoin="round"
                vectorEffect="non-scaling-stroke"
                points={withValue
                  .map((p) => `${xPercent(p.total, range).toFixed(2)},${(100 - heightPct(value(p) as number)).toFixed(2)}`)
                  .join(" ")}
              />
            )}
            {showTrend && scale && (
              <line
                data-testid={`${testId}-trend`}
                className="stroke-ink-display"
                strokeWidth={2}
                strokeDasharray="6 4"
                vectorEffect="non-scaling-stroke"
                x1={xPercent(range.min, range)}
                y1={100 - heightPct(scale.min)}
                x2={xPercent(range.max, range)}
                y2={100 - heightPct(scale.max)}
              />
            )}
          </svg>
        )}

        {mode === "curve" &&
          withValue.map((p) => {
            const isActive = p.id === activeId
            return (
              <div
                key={p.id}
                data-histogram-id={p.id}
                data-active={isActive || undefined}
                className={cn(
                  "absolute -translate-x-1/2 translate-y-1/2 rounded-full transition-opacity duration-150",
                  isActive ? "z-10 h-3 w-3 bg-accent-display ring-2 ring-page" : "h-1.5 w-1.5 bg-ink-muted",
                  active && !isActive && "opacity-40",
                )}
                style={{
                  left: `${xPercent(p.total, range)}%`,
                  bottom: `${heightPct(value(p) as number).toFixed(2)}%`,
                }}
              />
            )
          })}
      </div>
    </section>
  )
}
