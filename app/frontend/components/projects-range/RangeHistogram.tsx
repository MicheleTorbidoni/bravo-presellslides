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
}) {
  const scale = React.useMemo(() => {
    const known = realProjects.map(value).filter((v): v is number => v != null && v > 0)
    if (known.length === 0) return null
    const lo = Math.log(Math.min(...known) * 0.75)
    const hi = Math.log(Math.max(...known) * 1.25)
    return { lo, hi, max: Math.max(...known) }
  }, [realProjects, value])

  const withValue = projects.filter((p) => (value(p) ?? 0) > 0)
  const active = projects.find((p) => p.id === activeId) ?? null

  function heightPct(v: number): number {
    if (!scale || scale.hi <= scale.lo) return 100
    const t = (Math.log(v) - scale.lo) / (scale.hi - scale.lo)
    return 8 + Math.min(1, Math.max(0, t)) * 92 // never fully flat
  }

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
        className="relative h-20 w-full border-b-2 border-hairline bg-surface sm:h-24"
        onMouseMove={handleMouseMove}
        onMouseLeave={() => onActiveChange(null)}
      >
        {withValue.map((p) => {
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
      </div>
    </section>
  )
}
