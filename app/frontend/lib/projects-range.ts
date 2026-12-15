// Fase 9 — "Range dei progetti": shared types and pure geometry/formatting
// helpers for the range strip. Pure and deterministic (no Intl, no window) so
// the SSR render matches the client render exactly.

export type RangeProject = {
  id: string
  year: number
  resources: number
  analysis_services: number // incl. the Canone (Excel: Macro + Canone + Servizi)
  subscription: number // the Canone
  analysis_net: number // analysis_services without the Canone
  total: number
  resources_share: number
  subscription_share: number
  employees: number | null
  revenue: number | null
}

export type ProjectsRangeTexts = {
  intro: string
  legend: {
    analysis: string
    resources: string
    subscription: string
    resources_hint: string
  }
}

export type Range = { min: number; max: number }

// Horizontal padding (in % of the strip width) kept free at each side, so the
// extreme bars don't sit on the strip's edge.
export const STRIP_PADDING_PCT = 4

export function rangeOf(projects: RangeProject[]): Range {
  if (projects.length === 0) return { min: 0, max: 0 }
  const totals = projects.map((p) => p.total)
  return { min: Math.min(...totals), max: Math.max(...totals) }
}

// Linear position of a total on the strip, in % of its width.
export function xPercent(total: number, range: Range): number {
  const span = range.max - range.min
  const usable = 100 - 2 * STRIP_PADDING_PCT
  if (span <= 0) return 50
  return STRIP_PADDING_PCT + ((total - range.min) / span) * usable
}

// "€ 9.000" — rounded to the euro, "." as thousands separator.
export function formatEuro(value: number): string {
  const rounded = Math.round(value)
  const sign = rounded < 0 ? "-" : ""
  const digits = String(Math.abs(rounded)).replace(/\B(?=(\d{3})+(?!\d))/g, ".")
  return `€ ${sign}${digits}`
}

// Shown in the tooltip wherever a value is missing.
export const NOT_AVAILABLE = "n.d."

// Compact amount for revenue: "3,5M", "850k", "900". Deterministic (no Intl).
export function formatCompact(value: number): string {
  const abs = Math.abs(value)
  const fmt = (n: number) => {
    const s = n.toFixed(1).replace(/\.0$/, "")
    return s.replace(".", ",")
  }
  if (abs >= 1_000_000_000) return `${fmt(value / 1_000_000_000)}G`
  if (abs >= 1_000_000) return `${fmt(value / 1_000_000)}M`
  if (abs >= 1_000) return `${fmt(value / 1_000)}k`
  return String(Math.round(value))
}

// The project whose bar is closest to a horizontal pixel offset on the strip,
// or null when none is within maxDistancePx. Used by the hover handler, so
// overlapping bars stay reachable without per-bar hit areas.
export function nearestProject<T extends { total: number }>(
  xPx: number,
  widthPx: number,
  projects: T[],
  range: Range,
  maxDistancePx = 12,
): T | null {
  let best: T | null = null
  let bestDistance = Infinity
  for (const p of projects) {
    const distance = Math.abs((xPercent(p.total, range) / 100) * widthPx - xPx)
    if (distance < bestDistance) {
      best = p
      bestDistance = distance
    }
  }
  return bestDistance <= maxDistancePx ? best : null
}
