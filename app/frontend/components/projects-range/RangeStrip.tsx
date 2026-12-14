import { cn } from "@/lib/utils"
import {
  formatEuro,
  rangeOf,
  xPercent,
  type RangeProject,
} from "@/lib/projects-range"

// The horizontal strip of the "Range dei progetti" page. Every project is a
// thin, semi-transparent green bar placed linearly by its total: where projects
// cluster the bars overlap and the green saturates. An orange bar rises from
// the bottom of each, as tall as the Resources share of the total. Below: the
// min and max labels, each flag pointing at its bar, joined by an arrow.
//
// Pure HTML/CSS with %-based positions: responsive without measuring the DOM,
// and identical on SSR and client. Each bar is its own element
// ([data-project-id]) so hover/tooltip can hook onto it later.
export function RangeStrip({ projects }: { projects: RangeProject[] }) {
  const range = rangeOf(projects)
  const minX = xPercent(range.min, range)
  const maxX = xPercent(range.max, range)

  return (
    <div className="w-full">
      <div
        className="relative h-36 w-full border-y-2 border-hairline bg-accent-faded sm:h-48"
        data-testid="range-strip"
      >
        {projects.map((p) => (
          <div
            key={p.id}
            data-project-id={p.id}
            className="absolute inset-y-2 w-1.5 -translate-x-1/2 bg-chart-analysis/55 sm:w-2"
            style={{ left: `${xPercent(p.total, range)}%` }}
          >
            <div
              className="absolute inset-x-0 bottom-0 bg-chart-resources/75"
              style={{ height: `${(p.resources_share * 100).toFixed(2)}%` }}
            />
          </div>
        ))}
      </div>

      {projects.length > 0 && (
        <div className="relative mt-3 h-20" aria-label="Range degli importi">
          <RangeLabel x={minX} side="start" value={range.min} />
          <RangeLabel x={maxX} side="end" value={range.max} />
          <RangeArrow from={minX} to={maxX} />
        </div>
      )}
    </div>
  )
}

// A dark label with a small flag on top: for the min the flag sits on the
// label's left edge (aligned to the bar), for the max on its right edge.
function RangeLabel({
  x,
  side,
  value,
}: {
  x: number
  side: "start" | "end"
  value: number
}) {
  const isStart = side === "start"
  return (
    <div
      className={cn("absolute top-0", isStart ? "" : "-translate-x-full")}
      style={{ left: `${x}%` }}
      data-testid={isStart ? "range-min" : "range-max"}
    >
      <span
        aria-hidden
        className={cn(
          "absolute -top-2.5 h-0 w-0 border-b-[10px] border-b-ink-muted",
          isStart
            ? "left-0 border-r-[10px] border-r-transparent"
            : "right-0 border-l-[10px] border-l-transparent",
        )}
      />
      <span
        className={cn(
          "block whitespace-nowrap rounded-md bg-ink-muted px-3 py-1.5 font-display text-base font-semibold text-page tabular-nums sm:text-lg",
          isStart ? "rounded-tl-none" : "rounded-tr-none",
        )}
      >
        {formatEuro(value)}
      </span>
    </div>
  )
}

// The range arrow under the labels, in the primary (accent) colour, with a
// triangular cap at each end.
function RangeArrow({ from, to }: { from: number; to: number }) {
  return (
    <div
      aria-hidden
      className="absolute bottom-2 h-3"
      style={{ left: `${from}%`, width: `${to - from}%` }}
    >
      <span className="absolute inset-x-0 top-1/2 h-0.5 -translate-y-1/2 bg-accent" />
      <span className="absolute left-0 top-0 h-0 w-0 border-y-[6px] border-l-[10px] border-y-transparent border-l-accent" />
      <span className="absolute right-0 top-0 h-0 w-0 border-y-[6px] border-r-[10px] border-y-transparent border-r-accent" />
    </div>
  )
}
