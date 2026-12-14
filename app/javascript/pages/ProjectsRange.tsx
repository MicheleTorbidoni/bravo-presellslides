import { useMemo, useState } from "react"
import { Head } from "@inertiajs/react"
import { Layers } from "lucide-react"
import { AppShell } from "@/components/AppShell"
import { RangeStrip } from "@/components/projects-range/RangeStrip"
import { cn } from "@/lib/utils"
import {
  rangeOf,
  type ProjectsRangeTexts,
  type RangeProject,
} from "@/lib/projects-range"

const TITLE = "Range dei progetti"
const DESCRIPTION =
  "Tutti i progetti Bravo conclusi, in forma anonima, su una striscia in scala lineare: minimo, massimo, cluster e peso delle Risorse sul totale."

export default function ProjectsRange({
  texts,
  projects,
  plausible_projects,
}: {
  texts: ProjectsRangeTexts
  projects: RangeProject[]
  plausible_projects: RangeProject[]
}) {
  // On by default on every visit, never remembered (same initial state on SSR
  // and client).
  const [withPlausible, setWithPlausible] = useState(true)

  // The range is always the real one: plausible invoices sit strictly inside
  // it, so the min/max labels never move.
  const range = useMemo(() => rangeOf(projects), [projects])

  // The orange bars are drawn in value, on a fixed scale: the highest real
  // Resources reaches the full bar height (plausible ones never exceed it), so
  // toggling the plausible invoices never rescales them.
  const resourcesMax = useMemo(
    () => Math.max(0, ...projects.map((p) => p.resources)),
    [projects],
  )

  // Real + plausible, sorted by total so the paint order doesn't single out
  // either group: in the view they are indistinguishable.
  const shown = useMemo(() => {
    const all = withPlausible ? [...projects, ...plausible_projects] : projects
    return [...all].sort((a, b) => a.total - b.total || a.id.localeCompare(b.id))
  }, [projects, plausible_projects, withPlausible])

  return (
    <AppShell width="wide">
      <Head title={TITLE}>
        <meta name="description" content={DESCRIPTION} />
        <meta property="og:title" content={TITLE} />
        <meta property="og:description" content={DESCRIPTION} />
      </Head>

      <h1>{TITLE}</h1>
      <p className="mt-3 max-w-3xl">{texts.intro}</p>

      <div className="mt-6 flex items-center justify-between gap-4">
        <ul
          className="m-0 flex list-none flex-wrap items-center gap-x-6 gap-y-2 p-0"
          aria-label="Legenda"
        >
          <li className="m-0 flex items-center gap-2">
            <span aria-hidden className="h-3 w-3 rounded-full bg-chart-analysis" />
            {texts.legend.analysis}
          </li>
          <li className="m-0 flex items-center gap-2">
            <span aria-hidden className="h-3 w-3 rounded-full bg-chart-resources" />
            {texts.legend.resources}
            <span className="text-ink-muted">({texts.legend.resources_hint})</span>
          </li>
        </ul>
        {/* Deliberately discreet: icon only, muted, no visible hint. */}
        <button
          type="button"
          aria-pressed={withPlausible}
          aria-label="Includi progetti di esempio"
          data-testid="plausible-toggle"
          onClick={() => setWithPlausible((v) => !v)}
          className={cn(
            "inline-flex h-7 w-7 shrink-0 cursor-pointer items-center justify-center rounded-md transition-colors hover:bg-surface",
            withPlausible
              ? "text-ink-muted/60 hover:text-ink-muted"
              : "text-ink-muted/30 hover:text-ink-muted/60",
          )}
        >
          <Layers className="h-4 w-4" />
        </button>
      </div>

      <div className="mt-4">
        <RangeStrip
          projects={shown}
          range={range}
          resourcesMax={resourcesMax}
          legend={texts.legend}
        />
      </div>
    </AppShell>
  )
}
