import { Head } from "@inertiajs/react"
import { AppShell } from "@/components/AppShell"
import { RangeStrip } from "@/components/projects-range/RangeStrip"
import type { ProjectsRangeTexts, RangeProject } from "@/lib/projects-range"

const TITLE = "Range dei progetti"
const DESCRIPTION =
  "Tutti i progetti Bravo conclusi, in forma anonima, su una striscia in scala lineare: minimo, massimo, cluster e peso delle Risorse sul totale."

export default function ProjectsRange({
  texts,
  projects,
}: {
  texts: ProjectsRangeTexts
  projects: RangeProject[]
}) {
  return (
    <AppShell width="wide">
      <Head title={TITLE}>
        <meta name="description" content={DESCRIPTION} />
        <meta property="og:title" content={TITLE} />
        <meta property="og:description" content={DESCRIPTION} />
      </Head>

      <h1>{TITLE}</h1>
      <p className="mt-3 max-w-3xl">{texts.intro}</p>

      <ul
        className="mt-6 flex list-none flex-wrap items-center gap-x-6 gap-y-2 p-0"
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

      <div className="mt-6">
        <RangeStrip projects={projects} />
      </div>
    </AppShell>
  )
}
