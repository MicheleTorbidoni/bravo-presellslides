import { useCallback, useMemo, useState } from "react"
import { Head } from "@inertiajs/react"
import { ChartColumn, ChartSpline, Euro, Layers, TrendingUp, Users } from "lucide-react"
import { AppShell } from "@/components/AppShell"
import { RangeHistogram } from "@/components/projects-range/RangeHistogram"
import { RangeStrip } from "@/components/projects-range/RangeStrip"
import { cn } from "@/lib/utils"
import {
  formatCompact,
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
  // The two histograms under the strip: off on every visit, never remembered.
  const [showRevenue, setShowRevenue] = useState(false)
  const [showEmployees, setShowEmployees] = useState(false)
  // Histograms as columns or as a curve (to compare and then keep one), and the
  // "linear growth" perception line over both. Off on every visit.
  const [asCurve, setAsCurve] = useState(false)
  const [showTrend, setShowTrend] = useState(false)
  const anyHistogram = showRevenue || showEmployees
  // Hovered project, shared by the strip and the histograms.
  const [activeId, setActiveId] = useState<string | null>(null)
  const revenueOf = useCallback((p: RangeProject) => p.revenue, [])
  const employeesOf = useCallback((p: RangeProject) => p.employees, [])

  // The range is always the real one: plausible invoices sit strictly inside
  // it, so the min/max labels never move.
  const range = useMemo(() => rangeOf(projects), [projects])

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
            <span aria-hidden className="h-3 w-3 rounded-full bg-chart-subscription" />
            {texts.legend.subscription}
            <span className="text-ink-muted">({texts.legend.resources_hint})</span>
          </li>
          <li className="m-0 flex items-center gap-2">
            <span aria-hidden className="h-3 w-3 rounded-full bg-chart-resources" />
            {texts.legend.resources}
            <span className="text-ink-muted">({texts.legend.resources_hint})</span>
          </li>
        </ul>
        {/* Deliberately discreet: icons only, muted, no visible hint. */}
        <div className="flex shrink-0 items-center gap-1">
          <IconToggle
            pressed={showRevenue}
            onToggle={() => setShowRevenue((v) => !v)}
            label="Mostra istogramma del fatturato"
            testId="revenue-toggle"
          >
            <Euro className="h-4 w-4" />
          </IconToggle>
          <IconToggle
            pressed={showEmployees}
            onToggle={() => setShowEmployees((v) => !v)}
            label="Mostra istogramma dei dipendenti"
            testId="employees-toggle"
          >
            <Users className="h-4 w-4" />
          </IconToggle>
          {anyHistogram && (
            <>
              <IconToggle
                pressed={asCurve}
                onToggle={() => setAsCurve((v) => !v)}
                label={asCurve ? "Mostra come istogramma" : "Mostra come curva"}
                testId="curve-toggle"
              >
                {asCurve ? <ChartSpline className="h-4 w-4" /> : <ChartColumn className="h-4 w-4" />}
              </IconToggle>
              <IconToggle
                pressed={showTrend}
                onToggle={() => setShowTrend((v) => !v)}
                label="Mostra la crescita lineare"
                testId="trend-toggle"
              >
                <TrendingUp className="h-4 w-4" />
              </IconToggle>
            </>
          )}
          <IconToggle
            pressed={withPlausible}
            onToggle={() => setWithPlausible((v) => !v)}
            label="Includi progetti di esempio"
            testId="plausible-toggle"
          >
            <Layers className="h-4 w-4" />
          </IconToggle>
        </div>
      </div>

      <div className="mt-4">
        <RangeStrip
          projects={shown}
          range={range}
          legend={texts.legend}
          activeId={activeId}
          onActiveChange={setActiveId}
        />
        {showRevenue && (
          <RangeHistogram
            title="Fatturato"
            hint="scala logaritmica"
            testId="revenue-histogram"
            projects={shown}
            realProjects={projects}
            range={range}
            value={revenueOf}
            format={formatCompact}
            activeId={activeId}
            onActiveChange={setActiveId}
            mode={asCurve ? "curve" : "bars"}
            showTrend={showTrend}
          />
        )}
        {showEmployees && (
          <RangeHistogram
            title="Dipendenti"
            hint="scala logaritmica"
            testId="employees-histogram"
            projects={shown}
            realProjects={projects}
            range={range}
            value={employeesOf}
            format={(v) => String(Math.round(v))}
            activeId={activeId}
            onActiveChange={setActiveId}
            mode={asCurve ? "curve" : "bars"}
            showTrend={showTrend}
          />
        )}
      </div>
    </AppShell>
  )
}

// Small, muted icon-only toggle (aria-pressed), shared by the three controls
// next to the legend.
function IconToggle({
  pressed,
  onToggle,
  label,
  testId,
  children,
}: {
  pressed: boolean
  onToggle: () => void
  label: string
  testId: string
  children: React.ReactNode
}) {
  return (
    <button
      type="button"
      aria-pressed={pressed}
      aria-label={label}
      data-testid={testId}
      onClick={onToggle}
      className={cn(
        "inline-flex h-7 w-7 cursor-pointer items-center justify-center rounded-md transition-colors hover:bg-surface",
        pressed
          ? "text-ink-muted/60 hover:text-ink-muted"
          : "text-ink-muted/30 hover:text-ink-muted/60",
      )}
    >
      {children}
    </button>
  )
}
